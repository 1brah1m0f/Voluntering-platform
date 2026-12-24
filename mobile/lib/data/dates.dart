const _months = [
  'yanvar', 'fevral', 'mart', 'aprel', 'may', 'iyun', //
  'iyul', 'avqust', 'sentyabr', 'oktyabr', 'noyabr', 'dekabr',
];
const _weekdays = ['bazar ertəsi', 'çərşənbə axşamı', 'çərşənbə', 'cümə axşamı', 'cümə', 'şənbə', 'bazar'];

/// Whole days from today until [day]; negative once it has passed.
int daysUntil(DateTime day, DateTime now) =>
    // UTC, because a local day can have 23 or 25 hours.
    DateTime.utc(day.year, day.month, day.day).difference(DateTime.utc(now.year, now.month, now.day)).inDays;

String monthName(DateTime d) => _months[d.month - 1];
String weekday(DateTime d) => _weekdays[d.weekday - 1];

/// "26 dekabr 2026"
String formatDate(DateTime d) => '${d.day} ${monthName(d)} ${d.year}';

/// "1–9 fevral 2027", "28 yanvar 2027 – 3 fevral 2027"
String formatRange(DateTime? start, DateTime? end) {
  if (start == null || end == null) {
    final only = start ?? end;
    return only == null ? '' : formatDate(only);
  }
  if (start == end) return formatDate(end);
  if (start.year == end.year && start.month == end.month) return '${start.day}–${formatDate(end)}';
  return '${formatDate(start)} – ${formatDate(end)}';
}

/// "23 dekabr, 14:05"
String formatMoment(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t.day} ${monthName(t)}, ${two(t.hour)}:${two(t.minute)}';
}

/// "3 gün qalıb"
String daysLeft(int days) => switch (days) {
  < 0 => 'Bağlanıb',
  0 => 'Bu gün bitir',
  1 => 'Sabah bitir',
  // Programmes without a deadline carry a date far ahead.
  > 9999 => 'Daimi qəbul',
  _ => '$days gün qalıb',
};
