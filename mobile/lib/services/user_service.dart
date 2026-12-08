import 'package:flutter/foundation.dart';
import '../models/watch_providers.dart';
import 'api_client.dart';

class UserSummary {
  final String id;
  final String username;
  final bool followedByMe;
  final int? avatarVersion;

  UserSummary({required this.id, required this.username, required this.followedByMe, this.avatarVersion});

  factory UserSummary.fromJson(Map<String, dynamic> json) => UserSummary(
        id: json["id"]?.toString() ?? "",
        username: json["username"] as String? ?? "",
        followedByMe: json["followedByMe"] as bool? ?? false,
        avatarVersion: (json["avatarVersion"] as num?)?.toInt(),
      );
}

// genreIds: generi TMDB dei film. liked/disliked: chiavi "movie:27205" o "tv:1396".
// providerIds: piattaforme a cui l'utente è abbonato
class Preferences {
  final List<int> genreIds;
  final List<String> liked;
  final List<String> disliked;
  final List<int> providerIds;

  Preferences({
    required this.genreIds,
    required this.liked,
    required this.disliked,
    this.providerIds = const [],
  });

  factory Preferences.fromJson(Map<String, dynamic> json) => Preferences(
        genreIds: (json["genreIds"] as List<dynamic>? ?? []).map((g) => (g as num).toInt()).toList(),
        liked: (json["liked"] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
        disliked: (json["disliked"] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
        providerIds: (json["providerIds"] as List<dynamic>? ?? []).map((p) => (p as num).toInt()).toList(),
      );
}

// Persone (ricerca, seguire) e preferenze dell'utente
class UserService {
  // I propri abbonamenti, per tutta l'app (evidenziati in "Dove vederlo", filtri di Stasera e Match).
  // null finché non sono stati caricati
  static final ValueNotifier<Set<int>?> subscriptions = ValueNotifier(null);

  static Future<void> loadSubscriptions() async {
    try {
      final prefs = await UserService().getPreferences();
      subscriptions.value = prefs.providerIds.toSet();
    } catch (_) {
      // Riprovo alla prossima apertura
    }
  }

  // Le piattaforme di streaming in Italia tra cui scegliere i propri abbonamenti
  Future<List<StreamingProvider>> getProviders() async {
    final data = await ApiClient.get("/providers") as List;
    return data.map((p) => StreamingProvider.fromJson(p as Map<String, dynamic>)).toList();
  }

  Future<List<UserSummary>> search(String query) async {
    final data = await ApiClient.get("/users/search", query: {"query": query}) as List;
    return data.map((u) => UserSummary.fromJson(u as Map<String, dynamic>)).toList();
  }

  Future<void> follow(String userId) async {
    await ApiClient.post("/users/$userId/follow");
  }

  Future<void> unfollow(String userId) async {
    await ApiClient.delete("/users/$userId/follow");
  }

  // ---------- Blocchi e segnalazioni ----------

  Future<void> block(String userId) async {
    await ApiClient.post("/users/$userId/block");
  }

  Future<void> unblock(String userId) async {
    await ApiClient.delete("/users/$userId/block");
  }

  Future<List<UserSummary>> blocked() async {
    final data = await ApiClient.get("/users/me/blocks") as List;
    return data.map((u) => UserSummary.fromJson(u as Map<String, dynamic>)).toList();
  }

  // type: LOG (recensione), COMMENT, USER. reason: SPOILER, OFFENSIVE, SPAM, OTHER
  Future<void> report(String type, String targetId, String reason, {String? note}) async {
    await ApiClient.post("/reports", body: {
      "type": type,
      "targetId": targetId,
      "reason": reason,
      if (note != null && note.trim().isNotEmpty) "note": note.trim(),
    });
  }

  // ---------- Foto profilo ----------

  // La propria foto (versione), per le Impostazioni e il profilo: null = nessuna foto
  static final ValueNotifier<int?> myAvatarVersion = ValueNotifier(null);

  // Il server la ritaglia, la riduce e toglie i dati nascosti; restituisce la nuova versione
  Future<int> uploadAvatar(List<int> bytes, String filename) async {
    final data = await ApiClient.postFile("/users/me/avatar", bytes, filename) as Map<String, dynamic>;
    final version = (data["avatarVersion"] as num).toInt();
    myAvatarVersion.value = version;
    return version;
  }

  Future<void> removeAvatar() async {
    await ApiClient.delete("/users/me/avatar");
    myAvatarVersion.value = null;
  }

  // ---------- Account ----------

  // Tutti i propri dati (diario, recensioni, liste...) come documento JSON
  Future<Map<String, dynamic>> exportData() async {
    return await ApiClient.get("/users/me/export") as Map<String, dynamic>;
  }

  // Cambio password: restituisce il nuovo token (quelli vecchi, su tutti i dispositivi, non valgono più)
  Future<String> changePassword(String current, String next) async {
    final data = await ApiClient.post("/users/me/password",
        body: {"currentPassword": current, "newPassword": next}) as Map<String, dynamic>;
    return data["token"] as String;
  }

  // Esce da tutti i dispositivi, compreso questo
  Future<void> logoutEverywhere() async {
    await ApiClient.post("/users/me/logout-all");
  }

  // Cancellazione definitiva: serve la password
  Future<void> deleteAccount(String password) async {
    await ApiClient.post("/users/me/delete", body: {"password": password});
  }

  Future<Preferences> getPreferences() async {
    final data = await ApiClient.get("/users/me/preferences");
    return Preferences.fromJson(data as Map<String, dynamic>);
  }

  // I campi null non vengono modificati
  Future<Preferences> savePreferences({
    List<int>? genreIds,
    List<String>? liked,
    List<String>? disliked,
    List<int>? providerIds,
  }) async {
    final data = await ApiClient.put("/users/me/preferences", body: {
      "genreIds": genreIds,
      "liked": liked,
      "disliked": disliked,
      "providerIds": providerIds,
    });
    final prefs = Preferences.fromJson(data as Map<String, dynamic>);
    subscriptions.value = prefs.providerIds.toSet();
    return prefs;
  }
}
