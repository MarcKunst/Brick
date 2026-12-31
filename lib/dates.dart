const weekdayShort = ['ma', 'di', 'wo', 'do', 'vr', 'za', 'zo'];
const weekdayLong = [
  'maandag',
  'dinsdag',
  'woensdag',
  'donderdag',
  'vrijdag',
  'zaterdag',
  'zondag',
];
const months = [
  'januari',
  'februari',
  'maart',
  'april',
  'mei',
  'juni',
  'juli',
  'augustus',
  'september',
  'oktober',
  'november',
  'december',
];

String two(int n) => n.toString().padLeft(2, '0');

String dayKey(DateTime d) => '${d.year}-${two(d.month)}-${two(d.day)}';

/// Kale datum in UTC, zodat zomer- en wintertijd het tellen van dagen niet verstoren.
DateTime dateOnly(DateTime d) => DateTime.utc(d.year, d.month, d.day);

DateTime parseDay(String key) {
  final p = key.split('-').map(int.parse).toList();
  return DateTime.utc(p[0], p[1], p[2]);
}

DateTime addDays(DateTime d, int n) => DateTime.utc(d.year, d.month, d.day + n);

DateTime mondayOf(DateTime d) => addDays(d, 1 - d.weekday);

String longDate(DateTime d) =>
    '${weekdayLong[d.weekday - 1]} ${d.day} ${months[d.month - 1]}';

String relativeDate(DateTime d, DateTime today) {
  final diff = d.difference(today).inDays;
  if (diff == 0) return 'Vandaag';
  if (diff == 1) return 'Morgen';
  if (diff == -1) return 'Gisteren';
  final year = d.year == today.year ? '' : ' ${d.year}';
  return '${d.day} ${months[d.month - 1]}$year';
}

/// 'a', 'a en b', 'a, b en c'
String joinNl(List<String> parts) => parts.length < 2
    ? parts.join()
    : '${parts.sublist(0, parts.length - 1).join(', ')} en ${parts.last}';
