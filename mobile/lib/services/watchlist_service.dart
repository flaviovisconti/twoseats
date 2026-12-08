import 'package:flutter/foundation.dart';
import 'api_client.dart';

// Lista "Da vedere" dell'utente
class WatchlistService {
  // Cambia ogni volta che la lista viene modificata: profilo e Home lo ascoltano per aggiornarsi
  static final ValueNotifier<int> changes = ValueNotifier(0);

  Future<bool> contains(String mediaType, String tmdbId) async {
    final data = await ApiClient.get("/watchlist/status/$mediaType/$tmdbId");
    return (data as Map<String, dynamic>)["inWatchlist"] as bool? ?? false;
  }

  Future<void> add(String mediaType, String tmdbId) async {
    await ApiClient.post("/watchlist", body: {"mediaType": mediaType, "tmdbId": tmdbId});
    changes.value++;
  }

  Future<void> remove(String mediaType, String tmdbId) async {
    await ApiClient.delete("/watchlist/$mediaType/$tmdbId");
    changes.value++;
  }
}
