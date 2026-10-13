import 'api_client.dart';

// Una segnalazione aperta, con il contenuto segnalato. reports = quante persone l'hanno segnalato.
// content null se il contenuto è già stato cancellato dall'autore
class ReportItem {
  final String id;
  final String type; // LOG (recensione), COMMENT, USER
  final String reason;
  final String? note;
  final String? reporter;
  final DateTime? createdAt;
  final int reports;
  final String? authorId;
  final String? author;
  final int? authorAvatarVersion;
  final String? title;
  final String? content;

  ReportItem({
    required this.id,
    required this.type,
    required this.reason,
    this.note,
    this.reporter,
    this.createdAt,
    required this.reports,
    this.authorId,
    this.author,
    this.authorAvatarVersion,
    this.title,
    this.content,
  });

  // Recensioni e commenti si possono togliere; per un utente, la sua foto profilo
  bool get canRemove => type == "USER" ? authorAvatarVersion != null : content != null;

  factory ReportItem.fromJson(Map<String, dynamic> json) => ReportItem(
        id: json["id"].toString(),
        type: json["type"] as String? ?? "",
        reason: json["reason"] as String? ?? "OTHER",
        note: json["note"] as String?,
        reporter: json["reporter"] as String?,
        createdAt: DateTime.tryParse(json["createdAt"]?.toString() ?? ""),
        reports: (json["reports"] as num?)?.toInt() ?? 1,
        authorId: json["authorId"]?.toString(),
        author: json["author"] as String?,
        authorAvatarVersion: (json["authorAvatarVersion"] as num?)?.toInt(),
        title: json["title"] as String?,
        content: json["content"] as String?,
      );
}

// Pannello dei moderatori (username elencati in cinemapp.moderators sul server)
class ModerationService {
  // moderator = l'utente può gestire le segnalazioni; open = quante sono da controllare
  Future<({bool moderator, int open})> status() async {
    final data = await ApiClient.get("/moderation/status") as Map<String, dynamic>;
    return (moderator: data["moderator"] as bool? ?? false, open: (data["open"] as num?)?.toInt() ?? 0);
  }

  Future<List<ReportItem>> openReports() async {
    final data = await ApiClient.get("/moderation/reports") as List;
    return data.map((r) => ReportItem.fromJson(r as Map<String, dynamic>)).toList();
  }

  // action: DISMISS (archivia) o REMOVE (togli recensione o commento)
  Future<void> decide(String reportId, String action) async {
    await ApiClient.post("/moderation/reports/$reportId", body: {"action": action});
  }
}
