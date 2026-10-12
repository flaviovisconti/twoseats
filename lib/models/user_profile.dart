import 'feed_post.dart';
import 'movie.dart';

class UserProfile {
  final String userId;
  final String username;
  final int filmCount;
  final int logCount;
  final int reviewCount;
  final double? averageRating;
  final int likesReceived;
  final List<FeedPost> posts;
  final List<Movie> watchlist; // da vedere, dal più recente

  UserProfile({
    required this.userId,
    required this.username,
    required this.filmCount,
    required this.logCount,
    required this.reviewCount,
    this.averageRating,
    required this.likesReceived,
    required this.posts,
    required this.watchlist,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final List<dynamic> posts = json["posts"] as List<dynamic>? ?? [];
    final List<dynamic> watchlist = json["watchlist"] as List<dynamic>? ?? [];

    return UserProfile(
      userId: json["userId"]?.toString() ?? "",
      username: json["username"] as String? ?? "",
      filmCount: (json["filmCount"] as num?)?.toInt() ?? 0,
      logCount: (json["logCount"] as num?)?.toInt() ?? 0,
      reviewCount: (json["reviewCount"] as num?)?.toInt() ?? 0,
      averageRating: (json["averageRating"] as num?)?.toDouble(),
      likesReceived: (json["likesReceived"] as num?)?.toInt() ?? 0,
      posts: posts
          .map((p) => FeedPost.fromJson(p as Map<String, dynamic>))
          .toList(),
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
