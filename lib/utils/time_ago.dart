// Trasforma una data in un testo breve tipo "5 min fa", "3 h fa", "2 g fa"
String timeAgo(DateTime? date) {
  if (date == null) return "";

  final diff = DateTime.now().difference(date);

  if (diff.inMinutes < 1) return "ora";
  if (diff.inMinutes < 60) return "${diff.inMinutes} min fa";
  if (diff.inHours < 24) return "${diff.inHours} h fa";
  if (diff.inDays < 7) return "${diff.inDays} g fa";

  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  return "$day/$month/${date.year}";
}
