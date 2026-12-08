import 'hijri_occasions.dart';
import 'prayer_calc.dart';

/// The occasions the home chip counts down to (fixed Hijri dates only; the
/// disputed ones are left out on purpose).
enum CountdownOccasion {
  newYear(1, 1),
  ashura(1, 10),
  ramadan(9, 1),
  lastTen(9, 21, days: 10),
  eidFitr(10, 1),
  shawwalSix(10, 2, days: 6),
  firstTen(12, 1, days: 10),
  arafah(12, 9),
  eidAdha(12, 10);

  const CountdownOccasion(this.month, this.day, {this.days = 1});

  final int month;
  final int day;
  final int days;
}

/// The next occasion to count down to from [today] and how many days
/// remain (0: it starts today). [offset]: days added to the Umm al-Qura
/// date (the reader's setting, or the online calendar's difference).
({CountdownOccasion occasion, DateTime start, int days}) nextCountdown(
  DateTime today,
  int offset,
) {
  final day = DateTime(today.year, today.month, today.day);
  final year = hijriOf(day, offset).hYear;
  ({CountdownOccasion occasion, DateTime start, int days})? best;
  for (var y = year; y <= year + 1; y++) {
    for (final o in CountdownOccasion.values) {
      final start = gregorianOf(y, o.month, o.day, offset);
      final left = daysUntil(day, start);
      if (left < 0) continue;
      if (best == null || left < best.days) {
        best = (occasion: o, start: start, days: left);
      }
    }
    if (best != null) break;
  }
  return best!;
}
