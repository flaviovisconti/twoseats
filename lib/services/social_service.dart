import '../models/feed_post.dart';
import '../models/post_comment.dart';
import '../models/user_profile.dart';
import '../models/year_recap.dart';
import 'api_client.dart';

// Stato di un like restituito dal backend dopo aver messo/tolto "Mi piace"
class LikeStatus {
  final int likeCount;
  final bool likedByMe;

  LikeStatus({required this.likeCount, required this.likedByMe});

  factory LikeStatus.fromJson(Map<String, dynamic> json) {
    return LikeStatus(
      likeCount: (json["likeCount"] as num?)?.toInt() ?? 0,
      likedByMe: json["likedByMe"] as bool? ?? false,
    );
  }
}

// Recensioni, Mi piace, commenti e profili. L'utente è sempre quello del token
class SocialService {
  // Recensioni mostrate nella scheda di un film o di una serie
  Future<List<FeedPost>> getMediaReviews(String mediaType, String tmdbId) async {
    final data = await ApiClient.get("/social/media/$mediaType/$tmdbId/reviews") as List;
    return data.map((json) => FeedPost.fromJson(json as Map<String, dynamic>)).toList();
  }

  // Feed "Amici": visioni votate di chi segui, 20 alla volta. before = data dell'ultima già caricata
  Future<FriendsFeedPage> getFriendsFeed({DateTime? before}) async {
    final data = await ApiClient.get(
      "/social/feed",
      query: before == null ? null : {"before": before.toIso8601String()},
    ) as Map<String, dynamic>;
    return FriendsFeedPage(
      posts: (data["posts"] as List? ?? []).map((p) => FeedPost.fromJson(p as Map<String, dynamic>)).toList(),
      following: (data["following"] as num?)?.toInt() ?? 0,
      hasMore: data["hasMore"] as bool? ?? false,
    );
  }

  Future<UserProfile> getUserProfile(String userId) async {
    final data = await ApiClient.get("/social/users/$userId/profile");
    return UserProfile.fromJson(data as Map<String, dynamic>);
  }

  Future<void> createLogPost(
    String tmdbId,
    String mediaType,
    double rating,
    String text,
    bool isRewatch,
    bool hasSpoilers,
  ) async {
    await ApiClient.post("/social/log", body: {
      "tmdbId": tmdbId,
      "mediaType": mediaType,
      "watchDate": DateTime.now().toIso8601String().split('T')[0],
      "rating": rating,
      "isRewatch": isRewatch,
      "text": text,
      "hasSpoilers": hasSpoilers,
    });
  }

  // Modifica di una propria visione (es. il voto dopo il Match). I campi null restano com'erano
  Future<void> updateLog(String logId, {double? rating, String? text, bool? hasSpoilers, bool? isRewatch}) async {
    await ApiClient.put("/social/log/$logId", body: {
      "rating": rating,
      "text": text,
      "hasSpoilers": hasSpoilers,
      "isRewatch": isRewatch,
    });
  }

  Future<void> deleteLog(String logId) async {
    await ApiClient.delete("/social/log/$logId");
  }

  Future<YearRecap> getYearRecap(String userId, int year) async {
    final data = await ApiClient.get("/social/users/$userId/recap", query: {"year": "$year"});
    return YearRecap.fromJson(data as Map<String, dynamic>);
  }

  Future<LikeStatus> likePost(String logId) async {
    final data = await ApiClient.post("/social/posts/$logId/like");
    return LikeStatus.fromJson(data as Map<String, dynamic>);
  }

  Future<LikeStatus> unlikePost(String logId) async {
    final data = await ApiClient.delete("/social/posts/$logId/like");
    return LikeStatus.fromJson(data as Map<String, dynamic>);
  }

  Future<List<PostComment>> getComments(String logId) async {
    final data = await ApiClient.get("/social/posts/$logId/comments") as List;
    return data.map((json) => PostComment.fromJson(json as Map<String, dynamic>)).toList();
  }

  Future<PostComment> addComment(String logId, String text) async {
    final data = await ApiClient.post("/social/posts/$logId/comments", body: {"text": text});
    return PostComment.fromJson(data as Map<String, dynamic>);
  }

  Future<void> deleteComment(String commentId) async {
    await ApiClient.delete("/social/comments/$commentId");
  }
}

// Una pagina del feed "Amici". following = quante persone segui (0: si invitano gli amici)
class FriendsFeedPage {
  final List<FeedPost> posts;
  final int following;
  final bool hasMore;

  FriendsFeedPage({required this.posts, required this.following, required this.hasMore});
}
