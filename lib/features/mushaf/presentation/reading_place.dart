import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/user_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../mushaf_providers.dart';

/// The reading screens on the stack (the page view, «آية آية», the
/// continuous view), the one on top last.
///
/// A jump (the search, the index, a bookmark, a link …) opens a *visit*:
/// the reader looks around and the place «تابع القراءة» opens stays where
/// it was, however many pages are turned, until «تابع من هنا».
class ReadingPlaces {
  final _open = <ReadingPlace>[];

  /// The reading screen on top is on a visit.
  bool get visitingOnTop => _open.isNotEmpty && _open.last.visiting;
}

/// One reading screen's place in [ReadingPlaces].
class ReadingPlace {
  ReadingPlace(this._places, {this.visiting = false}) {
    _places._open.add(this);
  }

  final ReadingPlaces _places;

  /// A visit: the saved position stays where it is.
  bool visiting;

  /// The saved position was moved by another reading screen (one opened
  /// over this one): this one shows an older place.
  bool behind = false;

  /// Whether this screen may move the saved position: not on a visit, nor
  /// while a visit is open over it (a recitation heard there turns the
  /// pages under it too).
  bool get maySave {
    final at = _places._open.indexOf(this);
    return at >= 0 && !_places._open.skip(at).any((p) => p.visiting);
  }

  /// No other reading screen is open.
  bool get alone => _places._open.length == 1;

  /// This screen moved the saved position (or went back to it).
  void moved() {
    for (final p in _places._open) {
      p.behind = p != this;
    }
  }

  void dispose() => _places._open.remove(this);
}

final readingPlacesProvider = Provider<ReadingPlaces>((_) => ReadingPlaces());

/// The saved position, and its page in the edition being read; null while
/// nothing is saved.
Future<({ReadingPositionRow row, int page})?> savedPlace(
  ProviderContainer container,
) async {
  final row = await container.read(userDatabaseProvider).position();
  if (row == null) return null;
  final page = row.edition == container.read(editionProvider).name
      ? row.page
      : await container.read(versePageProvider((row.surah, row.ayah)).future);
  return (row: row, page: page);
}

/// Under the page while the reader is on a visit: «موضعك محفوظ · ارجع
/// لموضعي · تابع من هنا». It takes its own room, so it never lies over the
/// text, the reading bar or the player.
class VisitBar extends StatelessWidget {
  const VisitBar({super.key, required this.onReturn, required this.onContinue});

  /// Back to the saved position.
  final VoidCallback onReturn;

  /// The place on screen becomes the reading position.
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = context.tokens.colors;
    return LayoutBuilder(
      builder: (context, box) {
        // Large text on a phone: the two buttons need the whole line, and
        // «ارجع لموضعي» says by itself that the place is kept.
        final roomy =
            box.maxWidth / MediaQuery.textScalerOf(context).scale(13) > 24;
        Widget label(String s) => FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(s, maxLines: 1, style: const TextStyle(fontSize: 13)),
        );
        final back = Semantics(
          hint: l.visitBackHint,
          child: TextButton(
            onPressed: onReturn,
            style: TextButton.styleFrom(
              foregroundColor: t.control,
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            child: label(l.visitBack),
          ),
        );
        final go = Semantics(
          hint: l.visitContinueHint,
          child: FilledButton(
            onPressed: onContinue,
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 40),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              tapTargetSize: MaterialTapTargetSize.padded,
              visualDensity: VisualDensity.standard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: label(l.visitContinue),
          ),
        );
        return Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Container(
              margin: const EdgeInsets.fromLTRB(8, 2, 8, 4),
              padding: const EdgeInsetsDirectional.only(start: 12, end: 6),
              decoration: BoxDecoration(
                color: t.paper,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: t.border),
              ),
              child: Material(
                type: MaterialType.transparency,
                child: Row(
                  children: roomy
                      ? [
                          Icon(
                            Icons.bookmark_added_outlined,
                            size: 18,
                            color: t.control,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              l.visitKept,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.3,
                                color: t.ink,
                              ),
                            ),
                          ),
                          back,
                          go,
                        ]
                      : [
                          Expanded(child: back),
                          const SizedBox(width: 6),
                          Expanded(child: go),
                        ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
