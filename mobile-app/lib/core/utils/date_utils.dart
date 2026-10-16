import 'package:intl/intl.dart';

import '../i18n/i18n.dart';

bool get _ta => currentLanguage == AppLanguage.ta;

const _months = {
  'Jan': 1, 'Feb': 2, 'Mar': 3, 'Apr': 4, 'May': 5, 'Jun': 6, //
  'Jul': 7, 'Aug': 8, 'Sep': 9, 'Oct': 10, 'Nov': 11, 'Dec': 12,
};

/// JS `Date.prototype.toString()`, e.g.
/// `Wed Oct 07 2026 10:00:00 GMT+0530 (India Standard Time)`.
final _jsDate = RegExp(
  r'^\w{3} (\w{3}) (\d{2}) (\d{4}) (\d{2}):(\d{2}):(\d{2}) GMT([+-])(\d{2})(\d{2})',
);

/// Parses a date from the API into local time. Accepts ISO-8601, a bare
/// `YYYY-MM-DD` (read as a local calendar date), and the JS `Date.toString()`
/// format some endpoints (`/users/audit-logs`) still emit. Null if unreadable.
DateTime? parseServerDate(String? value) {
  if (value == null || value.isEmpty) return null;
  final iso = DateTime.tryParse(value);
  if (iso != null) return iso.isUtc ? iso.toLocal() : iso;

  final m = _jsDate.firstMatch(value);
  final month = m == null ? null : _months[m.group(1)];
  if (m == null || month == null) return null;
  int g(int i) => int.parse(m.group(i)!);
  // Groups: 1 month, 2 day, 3 year, 4–6 time, 7 offset sign, 8–9 offset hh mm.
  final offset = Duration(hours: g(8), minutes: g(9));
  final asUtc = DateTime.utc(g(3), month, g(2), g(4), g(5), g(6));
  return (m.group(7) == '+' ? asUtc.subtract(offset) : asUtc.add(offset)).toLocal();
}

/// "just now", "5m ago", "3h ago", "2d ago", "3w ago", else "7 Oct 2026".
String timeAgo(DateTime date, {DateTime? now}) {
  final diff = (now ?? DateTime.now()).difference(date);
  if (_ta) {
    if (diff.inMinutes < 1) return 'இப்போது';
    if (diff.inHours < 1) return '${diff.inMinutes} நிமி. முன்';
    if (diff.inDays < 1) return '${diff.inHours} மணி முன்';
    if (diff.inDays < 7) return '${diff.inDays} நாள் முன்';
    if (diff.inDays < 30) return '${diff.inDays ~/ 7} வாரம் முன்';
    return DateFormat('d MMM yyyy').format(date);
  }
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inHours < 1) return '${diff.inMinutes}m ago';
  if (diff.inDays < 1) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  if (diff.inDays < 30) return '${diff.inDays ~/ 7}w ago';
  return DateFormat('d MMM yyyy').format(date);
}

/// Same cut-offs as the web dashboards (before 12, before 17, otherwise).
String greetingFor(DateTime time) {
  if (time.hour < 12) return tr('Good morning');
  if (time.hour < 17) return tr('Good afternoon');
  return tr('Good evening');
}

/// "Today", "Yesterday", "Oct 3" (this year) or "Oct 3, 2025".
String dayGroupLabel(DateTime date, {DateTime? now}) {
  final today = _dateOnly(now ?? DateTime.now());
  final day = _dateOnly(date);
  final days = today.difference(day).inDays;
  if (days == 0) return tr('Today');
  if (days == 1) return tr('Yesterday');
  return DateFormat(day.year == today.year ? 'MMM d' : 'MMM d, y').format(day);
}

/// Calendar days from today to [date] (0 = today, negative = past).
int daysUntil(DateTime date, {DateTime? now}) =>
    _dateOnly(date).difference(_dateOnly(now ?? DateTime.now())).inHours ~/ 24;

/// "Today", "Tomorrow", "In 5 days", or "Past" for [days] from [daysUntil].
String relativeDayLabel(int days) {
  if (days < 0) return tr('Past');
  if (days == 0) return tr('Today');
  if (days == 1) return tr('Tomorrow');
  return _ta ? '$days நாட்களில்' : 'In $days days';
}

/// "5 days left", "1 day left" or "Closes today" for an application deadline.
String daysLeftLabel(int days) {
  if (days <= 0) return tr('Closes today');
  if (_ta) return '$days நாட்கள் மீதம்';
  return days == 1 ? '1 day left' : '$days days left';
}

/// `YYYY-MM-DD` for query parameters.
String isoDate(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

/// First word of the display name, falling back to the username.
String firstName(String displayName, String userName) {
  final first = displayName.trim().split(RegExp(r'\s+')).first;
  return first.isNotEmpty ? first : userName;
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
