import 'dart:convert';
import 'package:http/http.dart' as http;

// Esito del round: i film in comune arrivano solo quando hanno finito entrambi
class MatchStatus {
  final bool bothFinished;
  final List<String> matchedTmdbIds;

  MatchStatus({required this.bothFinished, required this.matchedTmdbIds});

  factory MatchStatus.fromJson(Map<String, dynamic> json) {
    final List<dynamic> ids = json["matchedTmdbIds"] as List<dynamic>? ?? [];
    return MatchStatus(
      bothFinished: json["bothFinished"] as bool? ?? false,
      matchedTmdbIds: ids.map((e) => e.toString()).toList(),
    );
  }
}

class MatchService {
  static const String baseUrl = "http://192.168.1.194:8080/api/match";

  Future<String> createRoom(String userId) async {
    final response = await http.post(
      Uri.parse("$baseUrl/create"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"userId": userId}),
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return data["roomCode"] as String;
    } else {
      throw Exception(
          "Errore creazione stanza: ${response.statusCode} ${response.body}");
    }
  }

  // Lancia un'eccezione con un messaggio già leggibile se non si può entrare
  Future<void> joinRoom(String roomCode, String userId) async {
    final response = await http.post(
      Uri.parse("$baseUrl/join"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "roomCode": roomCode,
        "userId": userId,
      }),
    );

    if (response.statusCode == 200) return;
    if (response.statusCode == 404) {
      throw const MatchException(
          "Nessuna stanza con questo codice. Controlla le cifre.");
    }
    if (response.statusCode == 409) {
      throw const MatchException(
          "La stanza è già al completo: ci sono già due persone.");
    }
    throw Exception("Errore ingresso stanza: ${response.statusCode}");
  }

  Future<void> sendSwipe(
      String roomCode, String userId, String tmdbId, bool isLiked) async {
    final response = await http.post(
      Uri.parse("$baseUrl/swipe"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "roomCode": roomCode,
        "userId": userId,
        "tmdbId": tmdbId,
        "isLiked": isLiked,
      }),
    );

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception(
          "Errore invio swipe: ${response.statusCode} ${response.body}");
    }
  }

  Future<MatchStatus> finishMatch(String roomCode, String userId) async {
    final response = await http.post(
      Uri.parse("$baseUrl/finish/$roomCode/$userId"),
      headers: {"Content-Type": "application/json"},
    );

    if (response.statusCode != 200) {
      throw Exception(
          "Errore finish match: ${response.statusCode} ${response.body}");
    }
    return MatchStatus.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<MatchStatus> getResult(String roomCode) async {
    final response = await http.get(Uri.parse("$baseUrl/$roomCode/result"));

    if (response.statusCode != 200) {
      throw Exception("Errore risultato match: ${response.statusCode}");
    }
    return MatchStatus.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }
}

class MatchException implements Exception {
  final String message;

  const MatchException(this.message);

  @override
  String toString() => message;
}
