class FeedPost {
  final String logId;
  final String userId;
  final String username;
  final int? avatarVersion; // null: nessuna foto profilo, si mostra l'iniziale
  final String tmdbId;
  final String mediaType;
  final String? movieTitle;
  final String? posterPath;
  final double rating;
  final String? reviewText;
  final String watchDate;
  final DateTime? createdAt;
  final bool isRewatch;
  final bool? hasSpoilers;
  final int likeCount;
  final int commentCount;
  final bool likedByMe;
  final bool byFollowed; // l'autore è qualcuno che segui
  final List<String> watchedWith; // scelto nel Match insieme a queste persone

  FeedPost({
    required this.logId,
    required this.userId,
    required this.username,
    this.avatarVersion,
    required this.tmdbId,
    this.mediaType = "movie",
    this.movieTitle,
    this.posterPath,
    required this.rating,
    this.reviewText,
    required this.watchDate,
    this.createdAt,
    required this.isRewatch,
    this.hasSpoilers,
    required this.likeCount,
    required this.commentCount,
    required this.likedByMe,
    this.byFollowed = false,
    this.watchedWith = const [],
  });

  // Visione scelta nel Match e non ancora votata
  bool get isUnrated => rating <= 0;

  factory FeedPost.fromJson(Map<String, dynamic> json) {
    return FeedPost(
      logId: json["logId"]?.toString() ?? "",
      userId: json["userId"]?.toString() ?? "",
      username: json["username"] as String? ?? "",
      avatarVersion: (json["avatarVersion"] as num?)?.toInt(),
      tmdbId: json["tmdbId"]?.toString() ?? "",
      mediaType: json["mediaType"] == "tv" ? "tv" : "movie",
      movieTitle: json["movieTitle"] as String?,
      posterPath: json["posterPath"] as String?,
      rating: ((json["rating"]) as num?)?.toDouble() ?? 0.0,
      reviewText: json["reviewText"] as String?,
      watchDate: json["watchDate"] as String? ?? "",
      createdAt: DateTime.tryParse(json["createdAt"] as String? ?? ""),
      isRewatch: json["isRewatch"] as bool? ?? false,
      hasSpoilers: json["hasSpoilers"] as bool?,
      likeCount: (json["likeCount"] as num?)?.toInt() ?? 0,
      commentCount: (json["commentCount"] as num?)?.toInt() ?? 0,
      likedByMe: json["likedByMe"] as bool? ?? false,
      byFollowed: json["byFollowed"] as bool? ?? false,
      watchedWith: (json["watchedWith"] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
    );
  }
}
