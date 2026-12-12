import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/settings_guide.dart';
import '../../../core/ui/settings_guides.dart';
import '../../prayer/services/prayer_native.dart';
import '../../prayer/services/prayer_runtime.dart' show prayerNativeProvider;
import '../domain/signals.dart';
import '../suggestion_providers.dart';

/// «الأذان»: the one system page that fixes [p].
Future<void> fixAdhanProblem(PrayerNative native, AdhanProblem p) =>
    switch (p) {
      AdhanProblem.notifications => native.openNotificationSettings(),
      AdhanProblem.exact => native.requestExact(),
      AdhanProblem.channel => native.openChannelSettings(),
      AdhanProblem.fullScreen => native.requestFullScreen(),
      AdhanProblem.battery => native.openBatterySettings(),
    };

GuideTopic adhanGuideTopic(AdhanProblem p) => switch (p) {
  AdhanProblem.notifications => GuideTopic.notifications,
  AdhanProblem.exact => GuideTopic.exactAlarms,
  AdhanProblem.channel => GuideTopic.adhanChannel,
  AdhanProblem.fullScreen => GuideTopic.fullScreen,
  AdhanProblem.battery => GuideTopic.battery,
};

/// Whether [p] is still there, read again from the system.
Future<bool> adhanProblemFixed(WidgetRef ref, AdhanProblem p) async {
  final h = await ref.refresh(adhanHealthProvider.future);
  if (h == null) return true;
  return switch (p) {
    AdhanProblem.notifications => h.notifications,
    AdhanProblem.exact => h.exact,
    AdhanProblem.channel => h.channel,
    AdhanProblem.fullScreen => h.fullScreen,
    AdhanProblem.battery => h.battery,
  };
}

/// «كيف؟» for an adhan problem: the guide, its «افتح الإعداد» the same
/// link as the card's button.
class AdhanGuideButton extends ConsumerWidget {
  const AdhanGuideButton({super.key, required this.problem});

  final AdhanProblem problem;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SettingsGuideButton(
    guide: (context) => buildSettingsGuide(
      context,
      adhanGuideTopic(problem),
      open: () => fixAdhanProblem(ref.read(prayerNativeProvider), problem),
      isFixed: () => adhanProblemFixed(ref, problem),
    ),
  );
}
