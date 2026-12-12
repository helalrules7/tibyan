/// «خطة رمضان»: shown this many days before Ramadan.
const ramadanLead = 14;

/// Reading days before the last ten nights, which are for review.
const ramadanReadingDays = 20;

/// The five prayers' times of day as the plan groups them.
enum RamadanSlot { fajr, dhuhrAsr, maghribIsha }

class RamadanPlan {
  const RamadanPlan({
    required this.khatmas,
    required this.start,
    required this.daysBefore,
    required this.hijriYear,
    required this.minutesPerPage,
    required this.pagesPerDay,
    required this.perPrayer,
  });

  /// One or two.
  final int khatmas;

  /// 1 Ramadan (local date).
  final DateTime start;
  final int daysBefore;
  final int hijriYear;
  final double minutesPerPage;
  final int pagesPerDay;
  final int perPrayer;

  /// The last reading day (20 Ramadan); the ten after are review.
  DateTime get readingEnd =>
      start.add(const Duration(days: ramadanReadingDays - 1));

  /// Pages for each part of the day.
  int pagesAt(RamadanSlot s) => switch (s) {
    RamadanSlot.fajr => perPrayer,
    RamadanSlot.dhuhrAsr => perPrayer * 2,
    RamadanSlot.maghribIsha => perPrayer * 2,
  };

  int get minutesEach => (perPrayer * minutesPerPage).round();
}

/// The plan for [khatmas] of [pages] each, from the reader's own speed
/// ([minutesPerPage], 2 when unknown), read in the first twenty days after
/// the five prayers.
RamadanPlan buildRamadanPlan({
  required int khatmas,
  required DateTime start,
  required int daysBefore,
  required int hijriYear,
  double? minutesPerPage,
  int pages = 604,
}) {
  final perDay = (pages * khatmas / ramadanReadingDays).ceil();
  return RamadanPlan(
    khatmas: khatmas,
    start: start,
    daysBefore: daysBefore,
    hijriYear: hijriYear,
    minutesPerPage: minutesPerPage ?? 2,
    pagesPerDay: perDay,
    perPrayer: (perDay / 5).ceil(),
  );
}

/// Days from [today] to 1 Ramadan, by [hijriMonthDay] (the app's Hijri
/// engine with the reader's adjustment); null when it is more than
/// [ramadanLead] days off or already begun.
({int days, DateTime start, int year})? ramadanAhead(
  DateTime today,
  ({int month, int day, int year}) Function(DateTime) hijriMonthDay,
) {
  final d0 = DateTime(today.year, today.month, today.day);
  for (var d = 1; d <= ramadanLead; d++) {
    final day = d0.add(Duration(days: d));
    final h = hijriMonthDay(day);
    if (h.month == 9 && h.day == 1) return (days: d, start: day, year: h.year);
  }
  return null;
}
