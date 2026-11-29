// «البقاء في الخلفية» on the desktop (macOS, Windows, Linux): what the
// window's close button does. Kept running, the app stays in the tray (the
// Mac's menu bar) so the full adhan plays and the reminders still come;
// Linux has no system schedule, so there every reminder needs it.
//
// The first time the window is closed while an alert is on, the app asks;
// the answer is kept and can be changed in «الختمة والتذكيرات» › «على
// الكمبيوتر» (and in the prayer times' settings). «إبقاؤه في الخلفية» also
// turns on launch at login, so the alerts survive a restart.
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

import '../../core/platform/in_app_notices.dart';
import '../../core/router/app_router.dart';
import '../../core/settings/settings_controller.dart';
import '../../core/ui/desktop_window.dart';
import '../../core/ui/responsive.dart';
import '../../l10n/app_localizations.dart';
import '../adhkar/adhkar_providers.dart';
import '../prayer/domain/prayer_settings.dart';
import '../prayer/prayer_providers.dart';
import '../prayer/services/prayer_runtime.dart' show prayerDesktopProvider;

/// What closing the window does.
enum CloseAction {
  /// Not chosen yet: asked the first time an alert would be lost.
  ask,

  /// The window hides; the app stays in the tray.
  background,

  /// The app ends.
  quit,
}

typedef DesktopBackground = ({CloseAction close, bool launchAtLogin});

const desktopCloseKey = 'desktop.close.v1';
const desktopLoginKey = 'desktop.login.v1';

/// The kept choice. Before it existed the tray was a prayer-times setting
/// (asked when prayer times were turned on): «نعم» there carries over as
/// [CloseAction.background], with its launch at login.
DesktopBackground readDesktopBackground(SharedPreferences prefs) {
  final kept = prefs.getString(desktopCloseKey);
  if (kept != null) {
    return (
      close: CloseAction.values.asNameMap()[kept] ?? CloseAction.ask,
      launchAtLogin: prefs.getBool(desktopLoginKey) ?? false,
    );
  }
  final prayer = PrayerSettings.decode(prefs.getString(prayerSettingsKey));
  return (
    close: prayer.tray ? CloseAction.background : CloseAction.ask,
    launchAtLogin: prayer.tray && prayer.launchAtLogin,
  );
}

final desktopBackgroundProvider =
    NotifierProvider<DesktopBackgroundController, DesktopBackground>(
      DesktopBackgroundController.new,
    );

class DesktopBackgroundController extends Notifier<DesktopBackground> {
  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  DesktopBackground build() => readDesktopBackground(_prefs);

  /// Keeps [close]; staying in the background also opens the app at login
  /// (hidden in the tray) and quitting stops that.
  Future<void> choose(CloseAction close) async {
    await _prefs.setString(desktopCloseKey, close.name);
    state = (close: close, launchAtLogin: state.launchAtLogin);
    if (close == CloseAction.background) await setLaunchAtLogin(true);
    if (close == CloseAction.quit) await setLaunchAtLogin(false);
  }

  /// Opens the app at login; false when the system refused.
  Future<bool> setLaunchAtLogin(bool on) async {
    final ok = await ref.read(prayerDesktopProvider).setLaunchAtLogin(on);
    if (!ok) return false;
    await _prefs.setBool(desktopLoginKey, on);
    state = (close: state.close, launchAtLogin: on);
    return true;
  }
}

/// Where the tray icon sits, in the interface language.
String desktopTrayPlace(AppLocalizations l) => switch (defaultTargetPlatform) {
  TargetPlatform.macOS => l.desktopPlaceMac,
  TargetPlatform.windows => l.desktopPlaceWindows,
  _ => l.desktopPlaceLinux,
};

/// Whether quitting now would lose an alert: prayer times (the app plays
/// the full adhan), the adhkar and salawat reminders, or on Linux any
/// reminder at all (only the running app shows them there).
bool desktopAlertsActive(
  PrayerSettings prayer,
  ({bool morningOn, bool eveningOn, bool salawatOn}) adhkar, {
  InAppNotices? inApp,
}) =>
    prayer.enabled ||
    adhkar.morningOn ||
    adhkar.eveningOn ||
    adhkar.salawatOn ||
    (inApp?.hasPending ?? false);

/// Keeps the tray and the close button in line with the choice; started
/// once at launch on the desktop.
class DesktopBackgroundRuntime {
  DesktopBackgroundRuntime(this._c);

  final ProviderContainer _c;
  bool _asking = false;

  void start() {
    if (!isDesktopPlatform) return;
    unawaited(_apply());
    _c.listen(desktopBackgroundProvider, (_, _) => unawaited(_apply()));
    _c.listen(
      settingsProvider.select((s) => s.resolvedLocale),
      (_, _) => unawaited(_relabel()),
    );
    DesktopWindow.onClose = _onClose;
  }

  AppLocalizations get _l =>
      lookupAppLocalizations(_c.read(settingsProvider).resolvedLocale);

  void _labels() {
    final l = _l;
    _c.read(prayerDesktopProvider)
      ..labels = (
        show: l.prayerTrayShow,
        stop: l.adhanStop,
        quit: l.prayerTrayQuit,
      )
      ..tooltip = l.appTitle;
  }

  Future<void> _apply() async {
    _labels();
    final on =
        _c.read(desktopBackgroundProvider).close == CloseAction.background;
    await _c.read(prayerDesktopProvider).setTray(on);
  }

  Future<void> _relabel() async {
    _labels();
    await _c.read(prayerDesktopProvider).relabel();
  }

  Future<void> _onClose() async {
    if (_asking) return;
    final desktop = _c.read(prayerDesktopProvider);
    switch (_c.read(desktopBackgroundProvider).close) {
      case CloseAction.background:
        await desktop.hideToTray();
      case CloseAction.quit:
        await desktop.quit();
      case CloseAction.ask:
        final a = _c.read(adhkarSettingsProvider);
        final active = desktopAlertsActive(_c.read(prayerSettingsProvider), (
          morningOn: a.morningOn,
          eveningOn: a.eveningOn,
          salawatOn: a.salawatOn,
        ), inApp: InAppNotices.instance);
        if (!active) {
          // Nothing to lose: closes as it always did (the Mac keeps the app
          // in the Dock), and the question waits for an alert.
          if (Platform.isMacOS) {
            await windowManager.hide();
          } else {
            await desktop.quit();
          }
          return;
        }
        _asking = true;
        final CloseAction? choice;
        try {
          choice = await _ask();
        } finally {
          _asking = false;
        }
        // Dismissed: the window stays open.
        if (choice == null) return;
        await _c.read(desktopBackgroundProvider.notifier).choose(choice);
        if (choice == CloseAction.background) {
          await desktop.hideToTray();
        } else {
          await desktop.quit();
        }
    }
  }

  Future<CloseAction?> _ask() async {
    final context = _c
        .read(appRouterProvider)
        .routerDelegate
        .navigatorKey
        .currentContext;
    if (context == null || !context.mounted) return CloseAction.quit;
    return showDialog<CloseAction>(
      context: context,
      builder: (context) => const DesktopCloseDialog(),
    );
  }
}

/// «إبقاء تبيان يعمل في الخلفية؟», asked on the first close while an
/// alert is on.
class DesktopCloseDialog extends StatelessWidget {
  const DesktopCloseDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      key: const ValueKey('desktop-close-ask'),
      title: Text(l.desktopCloseAskTitle),
      content: Text(l.desktopCloseAskBody(desktopTrayPlace(l))),
      actions: [
        TextButton(
          key: const ValueKey('desktop-close-quit'),
          onPressed: () => Navigator.pop(context, CloseAction.quit),
          child: Text(l.desktopCloseQuit),
        ),
        FilledButton(
          key: const ValueKey('desktop-close-keep'),
          autofocus: true,
          onPressed: () => Navigator.pop(context, CloseAction.background),
          child: Text(l.desktopCloseKeep),
        ),
      ],
    );
  }
}

/// The two switches: keep running after the window closes, and open at
/// login. In «الختمة والتذكيرات» and in the prayer times' settings.
class DesktopBackgroundTiles extends ConsumerWidget {
  const DesktopBackgroundTiles({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!isDesktopPlatform) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final s = ref.watch(desktopBackgroundProvider);
    final ctrl = ref.read(desktopBackgroundProvider.notifier);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SwitchListTile(
          key: const ValueKey('desktop-keep-running'),
          secondary: const Icon(Icons.notifications_active_outlined),
          title: Text(l.desktopKeepRunning),
          subtitle: Text(l.desktopKeepRunningHint(desktopTrayPlace(l))),
          value: s.close == CloseAction.background,
          onChanged: (v) =>
              ctrl.choose(v ? CloseAction.background : CloseAction.quit),
        ),
        SwitchListTile(
          key: const ValueKey('desktop-launch-at-login'),
          secondary: const Icon(Icons.power_settings_new),
          title: Text(l.prayerLaunchAtLogin),
          value: s.launchAtLogin,
          onChanged: ctrl.setLaunchAtLogin,
        ),
      ],
    );
  }
}
