import '../models/home_section.dart';
import '../models/movie.dart';
import '../models/watch_providers.dart';
import 'api_client.dart';

// Risultati di "Cosa guardo stasera?"
class TonightResult {
  final List<Movie> items;
  final bool hasMore;

  TonightResult(this.items, this.hasMore);
}

// "Sorprendimi": il titolo pescato, con i dettagli da mostrare e dove vederlo
class SurprisePick {
  final Movie movie;
  final List<String> details;
  final String? service;
  final bool onMyServices;

  SurprisePick(this.movie, this.details, this.service, this.onMyServices);

  factory SurprisePick.fromJson(Map<String, dynamic> json) => SurprisePick(
        Movie.fromJson(json["item"] as Map<String, dynamic>),
        (json["details"] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
        json["service"] as String?,
        json["onMyServices"] as bool? ?? false,
      );
}

class MovieService {
  // Un titolo a caso tra quelli che rispettano le scelte, saltando quelli in exclude ("movie:1")
  Future<SurprisePick> surprise({
    required String type,
    String? mood,
    int? maxRuntime,
    bool mine = false,
    double? minRating,
    String? era,
    Iterable<String> exclude = const [],
  }) async {
    final data = await ApiClient.get("/tonight/surprise", query: {
      "type": type,
      if (mood != null) "mood": mood,
      if (maxRuntime != null) "maxRuntime": "$maxRuntime",
      "mine": "$mine",
      if (minRating != null) "minRating": "$minRating",
      if (era != null) "era": era,
      if (exclude.isNotEmpty) "exclude": exclude.join(","),
    });
    return SurprisePick.fromJson(data as Map<String, dynamic>);
  }

  // type: "movie", "tv" o "all"; mine: solo sui propri abbonamenti
  Future<TonightResult> tonight({
    required String type,
    int? maxRuntime,
    String? mood,
    bool mine = false,
    int page = 1,
  }) async {
    final data = await ApiClient.get("/tonight", query: {
      "type": type,
      if (maxRuntime != null) "maxRuntime": "$maxRuntime",
      if (mood != null) "mood": mood,
      "mine": "$mine",
      "page": "$page",
    }) as Map<String, dynamic>;
    final items = (data["items"] as List<dynamic>? ?? [])
        .map((m) => Movie.fromJson(m as Map<String, dynamic>))
        .toList();
    return TonightResult(items, data["hasMore"] as bool? ?? false);
  }

  // Sezioni della Home. type: "all", "movie" o "tv"
  Future<List<HomeSection>> getHome(String type) async {
    final data = await ApiClient.get("/home", query: {"type": type}) as List;
    return data.map((json) => HomeSection.fromJson(json as Map<String, dynamic>)).toList();
  }

  // Scheda completa (con trama in italiano) di un film o di una serie
  Future<Movie> getMedia(String mediaType, String tmdbId) async {
    final data = await ApiClient.get("/media/$mediaType/$tmdbId");
    return Movie.fromJson(data as Map<String, dynamic>);
  }

  // Dove vederlo in Italia
  Future<WatchProviders> getProviders(String mediaType, String tmdbId) async {
    final data = await ApiClient.get("/media/$mediaType/$tmdbId/providers");
    return WatchProviders.fromJson(data as Map<String, dynamic>);
  }

  // Cerca film e serie TV insieme
  Future<List<Movie>> searchMovies(String query) async {
    final data = await ApiClient.get("/search", query: {"query": query}) as List;
    return data.map((json) => Movie.fromJson(json as Map<String, dynamic>)).toList();
  }
}
