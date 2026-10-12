import 'package:flutter/foundation.dart';
import 'api_client.dart';

class SeasonInfo {
  final int number;
  final String name;
  final int episodes; // episodi già usciti

  SeasonInfo(this.number, this.name, this.episodes);
}

// Fin dove è arrivato l'utente in una serie. last* null = non ha segnato niente;
// next* null = in pari con le uscite
class SeriesProgress {
  final List<SeasonInfo> seasons;
  final int? lastSeason;
  final int? lastEpisode;
  final int? nextSeason;
  final int? nextEpisode;

  SeriesProgress({
    required this.seasons,
    this.lastSeason,
    this.lastEpisode,
    this.nextSeason,
    this.nextEpisode,
  });

  bool get started => lastSeason != null;
  bool get caughtUp => started && nextSeason == null;

  factory SeriesProgress.fromJson(Map<String, dynamic> json) => SeriesProgress(
        seasons: (json["seasons"] as List<dynamic>? ?? [])
            .map((s) => SeasonInfo(
                  (s["number"] as num).toInt(),
                  s["name"] as String? ?? "",
                  (s["episodes"] as num?)?.toInt() ?? 0,
                ))
            .toList(),
        lastSeason: (json["lastSeason"] as num?)?.toInt(),
        lastEpisode: (json["lastEpisode"] as num?)?.toInt(),
        nextSeason: (json["nextSeason"] as num?)?.toInt(),
        nextEpisode: (json["nextEpisode"] as num?)?.toInt(),
      );
}

class SeriesService {
  // Cambia a ogni salvataggio: la Home lo ascolta per aggiornare "Continua a guardare"
  static final ValueNotifier<int> changes = ValueNotifier(0);

  Future<SeriesProgress> get(String tmdbId) async {
    final data = await ApiClient.get("/series/$tmdbId/progress");
    return SeriesProgress.fromJson(data as Map<String, dynamic>);
  }

  // Segna come visto fino all'episodio indicato
  Future<SeriesProgress> save(String tmdbId, int season, int episode) async {
    final data = await ApiClient.put("/series/$tmdbId/progress", body: {"season": season, "episode": episode});
    changes.value++;
    return SeriesProgress.fromJson(data as Map<String, dynamic>);
  }

  Future<void> reset(String tmdbId) async {
    await ApiClient.delete("/series/$tmdbId/progress");
    changes.value++;
  }
}
