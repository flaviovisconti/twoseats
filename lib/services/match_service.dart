import '../models/movie.dart';
import '../models/watch_providers.dart';
import 'api_client.dart';

// Esito di un round. Le liste arrivano solo a round concluso
class MatchStatus {
  final int round;
  final bool complete;
  final int finishedCount;
  final int memberCount;
  final int participants; // chi ha votato e conta nei risultati
  final List<String> matchedTmdbIds; // piaciuti a tutti
  final List<String> majorityTmdbIds; // piaciuti a più della metà
  final Map<String, int> likeCounts;
  final String? pickedTmdbId; // scelto con "Lo guardiamo"

  MatchStatus({
    required this.round,
    required this.complete,
    required this.finishedCount,
    required this.memberCount,
    required this.participants,
    required this.matchedTmdbIds,
    required this.majorityTmdbIds,
    required this.likeCounts,
    this.pickedTmdbId,
  });

  factory MatchStatus.fromJson(Map<String, dynamic> json) {
    List<String> ids(String key) =>
        (json[key] as List<dynamic>? ?? []).map((e) => e.toString()).toList();
    return MatchStatus(
      round: (json["round"] as num?)?.toInt() ?? 1,
      complete: json["complete"] as bool? ?? false,
      finishedCount: (json["finishedCount"] as num?)?.toInt() ?? 0,
      memberCount: (json["memberCount"] as num?)?.toInt() ?? 0,
      participants: (json["participants"] as num?)?.toInt() ?? 0,
      matchedTmdbIds: ids("matchedTmdbIds"),
      majorityTmdbIds: ids("majorityTmdbIds"),
      likeCounts: (json["likeCounts"] as Map<String, dynamic>? ?? {})
          .map((k, v) => MapEntry(k, (v as num).toInt())),
      pickedTmdbId: json["pickedTmdbId"]?.toString(),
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

class RoomMember {
  final String userId;
  final String username;
  final bool host;
  final bool finished; // ha finito di votare il round attuale

  RoomMember({required this.userId, required this.username, required this.host, required this.finished});

  factory RoomMember.fromJson(Map<String, dynamic> json) => RoomMember(
        userId: json["userId"]?.toString() ?? "",
        username: json["username"] as String? ?? "",
        host: json["host"] as bool? ?? false,
        finished: json["finished"] as bool? ?? false,
      );
}

// La stanza: chi c'è, chi l'ha creata, impostazioni in breve
class RoomInfo {
  final String roomCode;
  final String status; // WAITING, ACTIVE, COMPLETED
  final String mediaType;
  final String source; // "popular" o "watchlists"
  final String hostId;
  final int round;
  final String description;
  final List<RoomMember> members;

  RoomInfo({
    required this.roomCode,
    required this.status,
    required this.mediaType,
    required this.source,
    required this.hostId,
    required this.round,
    required this.description,
    required this.members,
  });

  bool get waiting => status == "WAITING";

  factory RoomInfo.fromJson(Map<String, dynamic> json) {
    return RoomInfo(
      roomCode: json["roomCode"] as String? ?? "",
      status: json["status"] as String? ?? "WAITING",
      mediaType: json["mediaType"] == "tv" ? "tv" : "movie",
      source: json["source"] == "watchlists" ? "watchlists" : "popular",
      hostId: json["hostId"]?.toString() ?? "",
      round: (json["round"] as num?)?.toInt() ?? 1,
      description: json["description"] as String? ?? "",
      members: (json["members"] as List<dynamic>? ?? [])
          .map((m) => RoomMember.fromJson(m as Map<String, dynamic>))
          .toList(),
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
    String? mood,
    int? maxRuntime,
    bool ourServices = false,
  }) async {
    final data = await ApiClient.post("/match/create", body: {
      "mediaType": mediaType,
      "source": source,
      if (genreId != null) "genreId": genreId,
      if (providerId != null) "providerId": providerId,
      if (mood != null) "mood": mood,
      if (maxRuntime != null) "maxRuntime": maxRuntime,
      "ourServices": ourServices,
    });
    return RoomInfo.fromJson(data as Map<String, dynamic>);
  }

  // Lancia ApiException con un messaggio già leggibile se non si può entrare
  Future<RoomInfo> joinRoom(String roomCode) async {
    final data = await ApiClient.post("/match/join", body: {"roomCode": roomCode});
    return RoomInfo.fromJson(data as Map<String, dynamic>);
  }

  Future<RoomInfo> getRoom(String roomCode) async {
    final data = await ApiClient.get("/match/$roomCode");
    return RoomInfo.fromJson(data as Map<String, dynamic>);
  }

  // Solo chi ha creato la stanza: si parte
  Future<RoomInfo> start(String roomCode) async {
    final data = await ApiClient.post("/match/$roomCode/start");
    return RoomInfo.fromJson(data as Map<String, dynamic>);
  }

  // I titoli del round attuale. Risponde 409 finché non si è dato il via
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

  // Solo chi ha creato la stanza: risultati senza aspettare chi non ha finito
  Future<MatchStatus> closeRound(String roomCode) async {
    final data = await ApiClient.post("/match/$roomCode/close");
    return MatchStatus.fromJson(data as Map<String, dynamic>);
  }

  Future<MatchStatus> getResult(String roomCode) async {
    final data = await ApiClient.get("/match/$roomCode/result");
    return MatchStatus.fromJson(data as Map<String, dynamic>);
  }

  // "Lo guardiamo": finisce nel diario di chi ha votato
  Future<MatchStatus> pick(String roomCode, String tmdbId) async {
    final data = await ApiClient.post("/match/$roomCode/pick", body: {"tmdbId": tmdbId});
    return MatchStatus.fromJson(data as Map<String, dynamic>);
  }
}
