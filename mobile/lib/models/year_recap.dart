import 'user_profile.dart';

class RecapTitle {
  final String tmdbId;
  final String mediaType;
  final String title;
  final String? posterPath;
  final double? rating;

  RecapTitle({required this.tmdbId, required this.mediaType, required this.title, this.posterPath, this.rating});

  static RecapTitle? fromJson(dynamic json) {
    if (json is! Map<String, dynamic>) return null;
    return RecapTitle(
      tmdbId: json["tmdbId"]?.toString() ?? "",
      mediaType: json["mediaType"] == "tv" ? "tv" : "movie",
      title: json["title"] as String? ?? "",
      posterPath: json["posterPath"] as String?,
      rating: (json["rating"] as num?)?.toDouble(),
    );
  }
}

// Il riepilogo di un anno di visioni
class YearRecap {
  final int year;
  final String username;
  final int titles;
  final int films;
  final int series;
  final int totalMinutes;
  final double? averageRating;
  final int reviews;
  final int fromMatch;
  final List<NamedCount> topGenres;
  final NamedCount? topDirector;
  final String? busiestMonth; // "marzo"
  final int busiestMonthCount;
  final List<RecapTitle> topRated;
  final RecapTitle? first;

  YearRecap({
    required this.year,
    required this.username,
    required this.titles,
    required this.films,
    required this.series,
    required this.totalMinutes,
    this.averageRating,
    required this.reviews,
    required this.fromMatch,
    required this.topGenres,
    this.topDirector,
    this.busiestMonth,
    this.busiestMonthCount = 0,
    required this.topRated,
    this.first,
  });

  factory YearRecap.fromJson(Map<String, dynamic> json) {
    final busiest = json["busiestMonth"] as Map<String, dynamic>?;
    return YearRecap(
      year: (json["year"] as num?)?.toInt() ?? DateTime.now().year,
      username: json["username"] as String? ?? "",
      titles: (json["titles"] as num?)?.toInt() ?? 0,
      films: (json["films"] as num?)?.toInt() ?? 0,
      series: (json["series"] as num?)?.toInt() ?? 0,
      totalMinutes: (json["totalMinutes"] as num?)?.toInt() ?? 0,
      averageRating: (json["averageRating"] as num?)?.toDouble(),
      reviews: (json["reviews"] as num?)?.toInt() ?? 0,
      fromMatch: (json["fromMatch"] as num?)?.toInt() ?? 0,
      topGenres: (json["topGenres"] as List<dynamic>? ?? [])
          .map(NamedCount.fromJson)
          .whereType<NamedCount>()
          .toList(),
      topDirector: NamedCount.fromJson(json["topDirector"]),
      busiestMonth: busiest?["label"] as String?,
      busiestMonthCount: (busiest?["count"] as num?)?.toInt() ?? 0,
      topRated: (json["topRated"] as List<dynamic>? ?? [])
          .map(RecapTitle.fromJson)
          .whereType<RecapTitle>()
          .toList(),
      first: RecapTitle.fromJson(json["first"]),
    );
  }
}
