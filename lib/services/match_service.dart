import '../models/movie.dart';
import '../models/watch_providers.dart';
import 'api_client.dart';

// Esito del round: i film in comune arrivano solo quando hanno finito entrambi
class MatchStatus {
  final int round;
  final bool bothFinished;
  final List<String> matchedTmdbIds;

  MatchStatus({required this.round, required this.bothFinished, required this.matchedTmdbIds});

  factory MatchStatus.fromJson(Map<String, dynamic> json) {
    final List<dynamic> ids = json["matchedTmdbIds"] as List<dynamic>? ?? [];
    return MatchStatus(
      round: (json["round"] as num?)?.toInt() ?? 1,
      bothFinished: json["bothFinished"] as bool? ?? false,
      matchedTmdbIds: ids.map((e) => e.toString()).toList(),
    );
  }
}

// I titoli di un round
class MatchRound {
  final int round;
  final String mediaType;
  final List<Movie> items;

  MatchRound({required this.round, required this.mediaType, required this.items});

  factory MatchRound.fromJson(Map<String, dynamic> json) {
    final type = json["mediaType"] == "tv" ? "tv" : "movie";
    return MatchRound(
      round: (json["round"] as num?)?.toInt() ?? 1,
      mediaType: type,
      items: (json["items"] as List<dynamic>? ?? [])
          .map((m) => Movie.fromJson(m as Map<String, dynamic>, mediaType: type))
          .toList(),
    );
  }
}

// Stanza appena creata o in cui si è entrati
class RoomInfo {
  final String roomCode;
  final String mediaType;
  final String source; // "popular" o "watchlists"

  RoomInfo({required this.roomCode, required this.mediaType, required this.source});

  factory RoomInfo.fromJson(Map<String, dynamic> json) {
    return RoomInfo(
      roomCode: json["roomCode"] as String? ?? "",
      mediaType: json["mediaType"] == "tv" ? "tv" : "movie",
      source: json["source"] == "watchlists" ? "watchlists" : "popular",
    );
  }
}

class Genre {
  final int id;
  final String name;

  Genre({required this.id, required this.name});

  factory Genre.fromJson(Map<String, dynamic> json) =>
      Genre(id: (json["id"] as num).toInt(), name: json["name"] as String? ?? "");
}

// Generi e piattaforme tra cui scegliere creando la stanza
class MatchOptions {
  final List<Genre> genres;
  final List<StreamingProvider> providers;

  MatchOptions({required this.genres, required this.providers});

  factory MatchOptions.fromJson(Map<String, dynamic> json) {
    return MatchOptions(
      genres: (json["genres"] as List<dynamic>? ?? [])
          .map((g) => Genre.fromJson(g as Map<String, dynamic>))
          .toList(),
      providers: (json["providers"] as List<dynamic>? ?? [])
          .map((p) => StreamingProvider.fromJson(p as Map<String, dynamic>))
          .toList(),
    );
  }
}

class MatchService {
  Future<MatchOptions> getOptions(String mediaType) async {
    final data = await ApiClient.get("/match/options", query: {"type": mediaType});
    return MatchOptions.fromJson(data as Map<String, dynamic>);
  }

  Future<RoomInfo> createRoom({
    required String mediaType,
    required String source,
    int? genreId,
    int? providerId,
  }) async {
    final data = await ApiClient.post("/match/create", body: {
      "mediaType": mediaType,
      "source": source,
      if (genreId != null) "genreId": genreId,
      if (providerId != null) "providerId": providerId,
    });
    return RoomInfo.fromJson(data as Map<String, dynamic>);
  }

  // Lancia ApiException con un messaggio già leggibile se non si può entrare
  Future<RoomInfo> joinRoom(String roomCode) async {
    final data = await ApiClient.post("/match/join", body: {"roomCode": roomCode});
    return RoomInfo.fromJson(data as Map<String, dynamic>);
  }

  // I titoli del round attuale. Con le liste "Da vedere" risponde 409
  // finché l'altra persona non è entrata
  Future<MatchRound> getRound(String roomCode) async {
    final data = await ApiClient.get("/match/$roomCode/movies");
    return MatchRound.fromJson(data as Map<String, dynamic>);
  }

  Future<MatchRound> nextRound(String roomCode, int fromRound) async {
    final data = await ApiClient.post("/match/$roomCode/next-round",
        query: {"fromRound": "$fromRound"});
    return MatchRound.fromJson(data as Map<String, dynamic>);
  }

  Future<void> sendSwipe(String roomCode, String tmdbId, bool isLiked) async {
    await ApiClient.post("/match/swipe", body: {
      "roomCode": roomCode,
      "tmdbId": tmdbId,
      "isLiked": isLiked,
    });
  }

  Future<MatchStatus> finishMatch(String roomCode) async {
    final data = await ApiClient.post("/match/finish/$roomCode");
    return MatchStatus.fromJson(data as Map<String, dynamic>);
  }

  Future<MatchStatus> getResult(String roomCode) async {
    final data = await ApiClient.get("/match/$roomCode/result");
    return MatchStatus.fromJson(data as Map<String, dynamic>);
  }
}
