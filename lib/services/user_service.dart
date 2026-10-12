import 'api_client.dart';

class UserSummary {
  final String id;
  final String username;
  final bool followedByMe;

  UserSummary({required this.id, required this.username, required this.followedByMe});

  factory UserSummary.fromJson(Map<String, dynamic> json) => UserSummary(
        id: json["id"]?.toString() ?? "",
        username: json["username"] as String? ?? "",
        followedByMe: json["followedByMe"] as bool? ?? false,
      );
}

// genreIds: generi TMDB dei film. liked/disliked: chiavi "movie:27205" o "tv:1396"
class Preferences {
  final List<int> genreIds;
  final List<String> liked;
  final List<String> disliked;

  Preferences({required this.genreIds, required this.liked, required this.disliked});

  factory Preferences.fromJson(Map<String, dynamic> json) => Preferences(
        genreIds: (json["genreIds"] as List<dynamic>? ?? []).map((g) => (g as num).toInt()).toList(),
        liked: (json["liked"] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
        disliked: (json["disliked"] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
      );
}

// Persone (ricerca, seguire) e preferenze dell'utente
class UserService {
  Future<List<UserSummary>> search(String query) async {
    final data = await ApiClient.get("/users/search", query: {"query": query}) as List;
    return data.map((u) => UserSummary.fromJson(u as Map<String, dynamic>)).toList();
  }

  Future<void> follow(String userId) async {
    await ApiClient.post("/users/$userId/follow");
  }

  Future<void> unfollow(String userId) async {
    await ApiClient.delete("/users/$userId/follow");
  }

  Future<Preferences> getPreferences() async {
    final data = await ApiClient.get("/users/me/preferences");
    return Preferences.fromJson(data as Map<String, dynamic>);
  }

  // I campi null non vengono modificati
  Future<Preferences> savePreferences({
    List<int>? genreIds,
    List<String>? liked,
    List<String>? disliked,
  }) async {
    final data = await ApiClient.put("/users/me/preferences", body: {
      "genreIds": genreIds,
      "liked": liked,
      "disliked": disliked,
    });
    return Preferences.fromJson(data as Map<String, dynamic>);
  }
}
