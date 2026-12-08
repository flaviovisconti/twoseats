// Dove si può vedere un titolo in Italia (dati JustWatch tramite TMDB)
class StreamingProvider {
  final int id;
  final String name;
  final String? logoPath;

  StreamingProvider({required this.id, required this.name, this.logoPath});

  factory StreamingProvider.fromJson(Map<String, dynamic> json) {
    return StreamingProvider(
      id: (json["id"] as num?)?.toInt() ?? 0,
      name: json["name"] as String? ?? "",
      logoPath: json["logoPath"] as String?,
    );
  }
}

class WatchProviders {
  final String? link;
  final List<StreamingProvider> streaming;
  final List<StreamingProvider> rent;
  final List<StreamingProvider> buy;

  WatchProviders({this.link, required this.streaming, required this.rent, required this.buy});

  bool get isEmpty => streaming.isEmpty && rent.isEmpty && buy.isEmpty;

  factory WatchProviders.fromJson(Map<String, dynamic> json) {
    List<StreamingProvider> list(String key) => (json[key] as List<dynamic>? ?? [])
        .map((p) => StreamingProvider.fromJson(p as Map<String, dynamic>))
        .toList();
    return WatchProviders(
      link: json["link"] as String?,
      streaming: list("streaming"),
      rent: list("rent"),
      buy: list("buy"),
    );
  }
}
