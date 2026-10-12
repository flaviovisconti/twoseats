// Un film o una serie TV. Si legge sia dalle risposte grezze di TMDB
// (title/name, release_date/first_air_date) sia da quelle del nostro backend
class Movie {
  final String id;
  final String mediaType; // "movie" o "tv"
  final String title;
  final String overview;
  final String posterPath;
  final String releaseDate;
  final double voteAverage;

  Movie({
    required this.id,
    this.mediaType = "movie",
    required this.title,
    required this.overview,
    required this.posterPath,
    required this.releaseDate,
    required this.voteAverage,
  });

  bool get isTv => mediaType == "tv";

  String get typeLabel => isTv ? "Serie TV" : "Film";

  String get year => releaseDate.length >= 4 ? releaseDate.substring(0, 4) : "";

  factory Movie.fromJson(Map<String, dynamic> json, {String? mediaType}) {
    final type = mediaType ??
        json['mediaType'] as String? ??
        json['media_type'] as String? ??
        "movie";

    return Movie(
      id: json['id']?.toString() ?? '',
      mediaType: type == "tv" ? "tv" : "movie",
      title: json['title'] ?? json['name'] ?? '',
      overview: json['overview'] ?? '',
      posterPath: json['poster_path'] ?? json['posterPath'] ?? '',
      releaseDate: json['release_date'] ??
          json['first_air_date'] ??
          json['releaseDate'] ??
          '',
      voteAverage: ((json['vote_average'] ?? json['voteAverage'] ?? 0) as num)
          .toDouble(),
    );
  }
}
