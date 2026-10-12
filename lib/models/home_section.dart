import 'movie.dart';

// Una riga della Home da scorrere in orizzontale
class HomeSection {
  final String key;
  final String title;
  final String? subtitle;
  final bool ranked; // classifica: si mostrano i numeri 1-10
  final List<Movie> items;

  HomeSection({
    required this.key,
    required this.title,
    this.subtitle,
    required this.ranked,
    required this.items,
  });

  factory HomeSection.fromJson(Map<String, dynamic> json) {
    final List<dynamic> items = json["items"] as List<dynamic>? ?? [];
    return HomeSection(
      key: json["key"] as String? ?? "",
      title: json["title"] as String? ?? "",
      subtitle: json["subtitle"] as String?,
      ranked: json["ranked"] as bool? ?? false,
      items: items
          .map((m) => Movie.fromJson(m as Map<String, dynamic>))
          .toList(),
    );
  }
}
