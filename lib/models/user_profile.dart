import 'feed_post.dart';
import 'movie.dart';

class NamedCount {
  final String name;
  final int count;

  NamedCount(this.name, this.count);

  static NamedCount? fromJson(dynamic json) {
    if (json is! Map<String, dynamic>) return null;
    return NamedCount(json["name"] as String? ?? "", (json["count"] as num?)?.toInt() ?? 0);
  }
}

class MonthCount {
  final String month; // "2026-05"
  final String label; // "mag"
  final int count;

  MonthCount(this.month, this.label, this.count);
}

// Statistiche del profilo calcolate dal diario
class ProfileStats {
  final int totalMinutes;
  final List<NamedCount> topGenres;
  final List<MonthCount> lastMonths;
  final NamedCount? topDirector;

  ProfileStats({
    required this.totalMinutes,
    required this.topGenres,
    required this.lastMonths,
    this.topDirector,
  });

  factory ProfileStats.fromJson(Map<String, dynamic> json) => ProfileStats(
        totalMinutes: (json["totalMinutes"] as num?)?.toInt() ?? 0,
        topGenres: (json["topGenres"] as List<dynamic>? ?? [])
            .map(NamedCount.fromJson)
            .whereType<NamedCount>()
            .toList(),
        lastMonths: (json["lastMonths"] as List<dynamic>? ?? [])
            .map((m) => MonthCount(
                  m["month"] as String? ?? "",
                  m["label"] as String? ?? "",
                  (m["count"] as num?)?.toInt() ?? 0,
                ))
            .toList(),
        topDirector: NamedCount.fromJson(json["topDirector"]),
      );
}

class UserProfile {
  final String userId;
  final String username;
  final int? avatarVersion; // null: nessuna foto profilo, si mostra l'iniziale
  final int filmCount;
  final int logCount;
  final int reviewCount;
  final double? averageRating;
  final int likesReceived;
  final List<FeedPost> posts;
  final List<Movie> watchlist; // da vedere, dal più recente
  final int followers;
  final int following;
  final bool followedByMe;
  final ProfileStats? stats;
  final int? compatibility; // % di gusti in comune con chi guarda il profilo
  final int commonTitles;
  final bool blockedByMe; // l'ho bloccato: diario e lista non arrivano

  UserProfile({
    required this.userId,
    required this.username,
    this.avatarVersion,
    required this.filmCount,
    required this.logCount,
    required this.reviewCount,
    this.averageRating,
    required this.likesReceived,
    required this.posts,
    required this.watchlist,
    this.followers = 0,
    this.following = 0,
    this.followedByMe = false,
    this.stats,
    this.compatibility,
    this.commonTitles = 0,
    this.blockedByMe = false,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final List<dynamic> posts = json["posts"] as List<dynamic>? ?? [];
    final List<dynamic> watchlist = json["watchlist"] as List<dynamic>? ?? [];

    return UserProfile(
      userId: json["userId"]?.toString() ?? "",
      username: json["username"] as String? ?? "",
      avatarVersion: (json["avatarVersion"] as num?)?.toInt(),
      filmCount: (json["filmCount"] as num?)?.toInt() ?? 0,
      logCount: (json["logCount"] as num?)?.toInt() ?? 0,
      reviewCount: (json["reviewCount"] as num?)?.toInt() ?? 0,
      averageRating: (json["averageRating"] as num?)?.toDouble(),
      likesReceived: (json["likesReceived"] as num?)?.toInt() ?? 0,
      posts: posts
          .map((p) => FeedPost.fromJson(p as Map<String, dynamic>))
          .toList(),
      followers: (json["followers"] as num?)?.toInt() ?? 0,
      following: (json["following"] as num?)?.toInt() ?? 0,
      followedByMe: json["followedByMe"] as bool? ?? false,
      compatibility: (json["compatibility"] as num?)?.toInt(),
      commonTitles: (json["commonTitles"] as num?)?.toInt() ?? 0,
      blockedByMe: json["blockedByMe"] as bool? ?? false,
      stats: json["stats"] is Map<String, dynamic>
          ? ProfileStats.fromJson(json["stats"] as Map<String, dynamic>)
          : null,
      watchlist: watchlist.map((w) {
        final item = w as Map<String, dynamic>;
        return Movie(
          id: item["tmdbId"]?.toString() ?? "",
          mediaType: item["mediaType"] == "tv" ? "tv" : "movie",
          title: item["title"] as String? ?? "",
          overview: "",
          posterPath: item["posterPath"] as String? ?? "",
          releaseDate: "",
          voteAverage: 0,
        );
      }).toList(),
    );
  }
}
