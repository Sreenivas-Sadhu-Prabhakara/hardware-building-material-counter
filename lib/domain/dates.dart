/// Dates, kept simple and English-only — the app shows a day, a month and a
/// due date, which does not justify a localisation dependency.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

const List<String> monthNames = <String>[
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// `YYYY-MM-DD`, in the phone's own time zone. Used as a day key and in export.
String formatDate(DateTime at) {
  final m = at.month.toString().padLeft(2, '0');
  final d = at.day.toString().padLeft(2, '0');
  return '${at.year}-$m-$d';
}

/// `HH:MM` on a 24-hour clock, in the phone's own time zone.
String formatTime(DateTime at) {
  final h = at.hour.toString().padLeft(2, '0');
  final m = at.minute.toString().padLeft(2, '0');
  return '$h:$m';
}

/// `10 Jan 2026`.
String formatDayMonthYear(DateTime at) =>
    '${at.day} ${monthNames[at.month - 1]} ${at.year}';

/// `10 Jan`, or `10 Jan 2025` when [at] is not in [now]'s year.
String formatDayMonth(DateTime at, {required DateTime now}) {
  final month = monthNames[at.month - 1];
  if (at.year == now.year) return '${at.day} $month';
  return '${at.day} $month ${at.year}';
}

/// Adds [months] calendar months to [at], clamping the day to the last day of
/// the target month (31 Jan + 1 month = 28/29 Feb). Keeps the time of day.
DateTime addMonths(DateTime at, int months) {
  final total = at.month - 1 + months;
  final year = at.year + (total ~/ 12);
  final monthIndex = total % 12;
  final month = monthIndex + 1;
  final lastDay = DateTime(year, month + 1, 0).day;
  final day = at.day <= lastDay ? at.day : lastDay;
  return DateTime(year, month, day, at.hour, at.minute, at.second);
}

/// The calendar day [at] falls on, counted in whole days, so "overdue by"
/// means a difference on the wall calendar rather than in elapsed hours.
int dayNumber(DateTime at) =>
    DateTime.utc(at.year, at.month, at.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

/// Whole calendar days from [from] to [to]; positive when [to] is later.
int daysBetween(DateTime from, DateTime to) => dayNumber(to) - dayNumber(from);
