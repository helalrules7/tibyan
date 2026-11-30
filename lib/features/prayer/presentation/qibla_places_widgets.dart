import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/user_database.dart' show QiblaSpotRow;
import '../../../core/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../mushaf/presentation/widgets/illuminated_frame.dart'
    show NumberFormatter;
import '../data/qibla_places_repository.dart';
import '../domain/qibla_places.dart';
import 'prayer_times_screen.dart' show prayerTimesLocation;

/// The qibla screen.
const qiblaLocation = '$prayerTimesLocation/qibla';

/// «أماكني», opened from the qibla screen only.
const qiblaPlacesLocation = '$qiblaLocation/places';

/// The qibla screen with its camera open to take [spot]'s photo.
String qiblaCaptureLocation(String spot) =>
    Uri(path: qiblaLocation, queryParameters: {'capture': spot}).toString();

String placeKindLabel(AppLocalizations l, QiblaPlaceKind k) => switch (k) {
  QiblaPlaceKind.home => l.qiblaKindHome,
  QiblaPlaceKind.work => l.qiblaKindWork,
  QiblaPlaceKind.mosque => l.qiblaKindMosque,
  QiblaPlaceKind.family => l.qiblaKindFamily,
  QiblaPlaceKind.study => l.qiblaKindStudy,
  QiblaPlaceKind.travel => l.qiblaKindTravel,
  QiblaPlaceKind.other => l.qiblaKindOther,
};

IconData placeKindIcon(QiblaPlaceKind k) => switch (k) {
  QiblaPlaceKind.home => Icons.home_outlined,
  QiblaPlaceKind.work => Icons.work_outline,
  QiblaPlaceKind.mosque => Icons.mosque_outlined,
  QiblaPlaceKind.family => Icons.family_restroom,
  QiblaPlaceKind.study => Icons.school_outlined,
  QiblaPlaceKind.travel => Icons.luggage_outlined,
  QiblaPlaceKind.other => Icons.place_outlined,
};

String roomKindLabel(AppLocalizations l, QiblaRoomKind k) => switch (k) {
  QiblaRoomKind.living => l.qiblaRoomLiving,
  QiblaRoomKind.kids => l.qiblaRoomKids,
  QiblaRoomKind.bedroom => l.qiblaRoomBedroom,
  QiblaRoomKind.hall => l.qiblaRoomHall,
  QiblaRoomKind.office => l.qiblaRoomOffice,
  QiblaRoomKind.other => l.qiblaRoomOther,
};

IconData roomKindIcon(QiblaRoomKind k) => switch (k) {
  QiblaRoomKind.living => Icons.weekend_outlined,
  QiblaRoomKind.kids => Icons.child_care,
  QiblaRoomKind.bedroom => Icons.bed_outlined,
  QiblaRoomKind.hall => Icons.chair_outlined,
  QiblaRoomKind.office => Icons.desk,
  QiblaRoomKind.other => Icons.meeting_room_outlined,
};

QiblaRoomKind roomKindOf(QiblaSpotRow s) =>
    byName(QiblaRoomKind.values, s.kind, QiblaRoomKind.other);

/// «أماكني» in the qibla screen: the way into the saved places, with how
/// many there are (or what they are for, before the first).
class QiblaPlacesCard extends ConsumerWidget {
  const QiblaPlacesCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = context.tokens.colors;
    final digits = NumberFormatter(Locale(l.localeName));
    final count = ref.watch(qiblaPlacesProvider).value?.length ?? 0;
    return Card(
      key: const ValueKey('qibla-places-card'),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(qiblaPlacesLocation),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: t.goldText.withValues(alpha: .14),
                child: Icon(Icons.bookmarks_outlined, color: t.goldText),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.qiblaPlacesTitle,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      count == 0
                          ? l.qiblaPlacesEmpty
                          : l.qiblaPlacesCount(digits(count)),
                      style: TextStyle(color: t.muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
