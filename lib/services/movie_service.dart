import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/home_section.dart';
import '../models/movie.dart';

class MovieService {
  static const String baseUrl = "http://192.168.1.194:8080/api";

  // I 10 film del round: li sceglie il server, uguali per entrambi gli utenti della stanza
  Future<List<Movie>> getRoundMovies(String roomCode) async {
    final response = await http.get(Uri.parse("$baseUrl/match/$roomCode/movies"));

    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body) as List<dynamic>;
      return data
          .map((json) => Movie.fromJson(json as Map<String, dynamic>))
          .toList();
    } else {
      throw Exception(
          "Errore nel recupero film: ${response.statusCode} ${response.body}");
    }
  }

  // Sezioni della Home. type: "all", "movie" o "tv"
  Future<List<HomeSection>> getHome(String? userId, String type) async {
    final query = userId == null ? "type=$type" : "type=$type&userId=$userId";
    final response = await http.get(Uri.parse("$baseUrl/home?$query"));

    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body) as List<dynamic>;
      return data
          .map((json) => HomeSection.fromJson(json as Map<String, dynamic>))
          .toList();
    } else {
      throw Exception("Errore nel recupero home: ${response.statusCode}");
    }
  }

  // Scheda completa (con trama in italiano) di un film o di una serie
  Future<Movie> getMedia(String mediaType, String tmdbId) async {
    final response = await http.get(Uri.parse("$baseUrl/media/$mediaType/$tmdbId"));

    if (response.statusCode == 200) {
      return Movie.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
    } else {
      throw Exception(
          "Errore nel recupero del titolo: ${response.statusCode} ${response.body}");
    }
  }

  // Cerca film e serie TV insieme
  Future<List<Movie>> searchMovies(String query) async {
    final response = await http.get(
      Uri.parse('$baseUrl/search?query=${Uri.encodeQueryComponent(query)}'),
    );

    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body) as List<dynamic>;
      return data
          .map((json) => Movie.fromJson(json as Map<String, dynamic>))
          .toList();
    } else {
      throw Exception("Errore nella ricerca: ${response.statusCode}");
    }
  }
}
