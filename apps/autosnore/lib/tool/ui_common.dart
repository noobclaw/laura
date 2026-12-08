/// Small formatters used by the CSV export.
String two(int n) => n.toString().padLeft(2, '0');

String formatClock(int epochMs) {
  final d = DateTime.fromMillisecondsSinceEpoch(epochMs);
  return '${two(d.hour)}:${two(d.minute)}';
}

String formatShortDate(int epochMs) {
  final d = DateTime.fromMillisecondsSinceEpoch(epochMs);
  return '${two(d.month)}/${two(d.day)}';
}
