import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

// Lista "Da vedere" dell'utente
class WatchlistService {
  static const String baseUrl = "http://192.168.1.194:8080/api/watchlist";

  // Cambia ogni volta che la lista viene modificata: il profilo lo ascolta per aggiornarsi
  static final ValueNotifier<int> changes = ValueNotifier(0);

  Future<bool> contains(String userId, String mediaType, String tmdbId) async {
    final response =
        await http.get(Uri.parse("$baseUrl/$userId/$mediaType/$tmdbId"));

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return data["inWatchlist"] as bool? ?? false;
    }
    throw Exception("Errore lista da vedere: ${response.statusCode}");
  }

  Future<void> add(String userId, String mediaType, String tmdbId) async {
    final response = await http.post(
      Uri.parse(baseUrl),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "userId": userId,
        "mediaType": mediaType,
        "tmdbId": tmdbId,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception("Errore aggiunta alla lista: ${response.statusCode}");
    }
    changes.value++;
  }

  Future<void> remove(String userId, String mediaType, String tmdbId) async {
    final response =
        await http.delete(Uri.parse("$baseUrl/$userId/$mediaType/$tmdbId"));

    if (response.statusCode != 204) {
      throw Exception("Errore rimozione dalla lista: ${response.statusCode}");
    }
    changes.value++;
  }
}
