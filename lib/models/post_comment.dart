class PostComment {
  final String id;
  final String logId;
  final String userId;
  final String username;
  final String text;
  final DateTime? createdAt;

  PostComment({
    required this.id,
    required this.logId,
    required this.userId,
    required this.username,
    required this.text,
    this.createdAt,
  });

  factory PostComment.fromJson(Map<String, dynamic> json) {
    return PostComment(
      id: json["id"]?.toString() ?? "",
      logId: json["logId"]?.toString() ?? "",
      userId: json["userId"]?.toString() ?? "",
      username: json["username"] as String? ?? "",
      text: json["text"] as String? ?? "",
      createdAt: DateTime.tryParse(json["createdAt"] as String? ?? ""),
    );
  }
}
