import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/feed_post.dart';
import '../models/post_comment.dart';
import '../models/user_profile.dart';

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

class SocialService {
  static const String baseUrl = "http://192.168.1.194:8080/api/social";

  // Recensioni mostrate nella scheda di un film o di una serie
  Future<List<FeedPost>> getMediaReviews(
      String mediaType, String tmdbId, String? viewerId) async {
    final base = "$baseUrl/media/$mediaType/$tmdbId/reviews";
    final uri = Uri.parse(viewerId == null ? base : "$base?viewerId=$viewerId");
    final response = await http.get(uri);

    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body) as List<dynamic>;
      return data
          .map((json) => FeedPost.fromJson(json as Map<String, dynamic>))
          .toList();
    } else {
      throw Exception("Errore nel recupero recensioni: ${response.statusCode}");
    }
  }

  // viewerId è chi guarda il profilo: serve al backend per calcolare likedByMe
  Future<UserProfile> getUserProfile(String userId, String? viewerId) async {
    final uri = viewerId == null
        ? Uri.parse("$baseUrl/users/$userId/profile")
        : Uri.parse("$baseUrl/users/$userId/profile?viewerId=$viewerId");
    final response = await http.get(uri);

    if (response.statusCode == 200) {
      return UserProfile.fromJson(
          jsonDecode(response.body) as Map<String, dynamic>);
    } else {
      throw Exception(
          "Errore nel recupero profilo: ${response.statusCode} ${response.body}");
    }
  }

  Future<void> createLogPost(
    String userId,
    String tmdbId,
    String mediaType,
    double rating,
    String text,
    bool isRewatch,
    bool hasSpoilers,
  ) async {
    final response = await http.post(
      Uri.parse("$baseUrl/log"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "userId": userId,
        "tmdbId": tmdbId,
        "mediaType": mediaType,
        "watchDate": DateTime.now().toIso8601String().split('T')[0],
        "rating": rating,
        "isRewatch": isRewatch,
        "text": text,
        "hasSpoilers": hasSpoilers,
      }),
    );

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception(
          "Errore pubblicazione recensione: ${response.statusCode} ${response.body}");
    }
  }

  Future<LikeStatus> likePost(String logId, String userId) async {
    final response = await http.post(
      Uri.parse("$baseUrl/posts/$logId/like"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"userId": userId}),
    );

    if (response.statusCode == 200) {
      return LikeStatus.fromJson(
          jsonDecode(response.body) as Map<String, dynamic>);
    } else {
      throw Exception("Errore Mi piace: ${response.statusCode} ${response.body}");
    }
  }

  Future<LikeStatus> unlikePost(String logId, String userId) async {
    final response = await http.delete(
      Uri.parse("$baseUrl/posts/$logId/like?userId=$userId"),
    );

    if (response.statusCode == 200) {
      return LikeStatus.fromJson(
          jsonDecode(response.body) as Map<String, dynamic>);
    } else {
      throw Exception(
          "Errore rimozione Mi piace: ${response.statusCode} ${response.body}");
    }
  }

  Future<List<PostComment>> getComments(String logId) async {
    final response = await http.get(Uri.parse("$baseUrl/posts/$logId/comments"));

    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body) as List<dynamic>;
      return data
          .map((json) => PostComment.fromJson(json as Map<String, dynamic>))
          .toList();
    } else {
      throw Exception(
          "Errore nel recupero commenti: ${response.statusCode} ${response.body}");
    }
  }

  Future<PostComment> addComment(
      String logId, String userId, String text) async {
    final response = await http.post(
      Uri.parse("$baseUrl/posts/$logId/comments"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"userId": userId, "text": text}),
    );

    if (response.statusCode == 201) {
      return PostComment.fromJson(
          jsonDecode(response.body) as Map<String, dynamic>);
    } else {
      throw Exception(
          "Errore invio commento: ${response.statusCode} ${response.body}");
    }
  }

  Future<void> deleteComment(String commentId, String userId) async {
    final response = await http.delete(
      Uri.parse("$baseUrl/comments/$commentId?userId=$userId"),
    );

    if (response.statusCode != 204) {
      throw Exception(
          "Errore cancellazione commento: ${response.statusCode} ${response.body}");
    }
  }
}
