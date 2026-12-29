import 'package:flutter_test/flutter_test.dart';
import 'package:hardware_counter/domain/dates.dart';

void main() {
  group('addMonths clamps the day to the end of the target month', () {
    test('31 Jan + 1 month = 28 Feb in a common year', () {
      expect(addMonths(DateTime(2026, 1, 31), 1), DateTime(2026, 2, 28));
    });
    test('31 Jan + 1 month = 29 Feb in a leap year', () {
      expect(addMonths(DateTime(2028, 1, 31), 1), DateTime(2028, 2, 29));
    });
    test('crosses a year boundary', () {
      expect(addMonths(DateTime(2026, 11, 15), 24), DateTime(2028, 11, 15));
      expect(addMonths(DateTime(2026, 12, 15), 2), DateTime(2027, 2, 15));
    });
    test('keeps the ordinary day', () {
      expect(addMonths(DateTime(2026, 6, 10), 60), DateTime(2031, 6, 10));
    });
  });

  test('daysBetween counts calendar days regardless of time of day', () {
    expect(
        daysBetween(DateTime(2026, 12, 20, 23), DateTime(2026, 12, 21, 1)), 1);
    expect(daysBetween(DateTime(2026, 12, 21), DateTime(2026, 12, 20)), -1);
    expect(daysBetween(DateTime(2026, 1, 1), DateTime(2026, 1, 1)), 0);
  });

  test('formatting', () {
    expect(formatDate(DateTime(2026, 3, 5)), '2026-03-05');
    expect(formatTime(DateTime(2026, 3, 5, 9, 7)), '09:07');
    expect(formatDayMonthYear(DateTime(2026, 3, 5)), '5 Mar 2026');
  });
}
