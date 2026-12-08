import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:stomp_dart_client/stomp_dart_client.dart';
import '../config/api_config.dart';
import 'api_client.dart';

// Un avviso: un'azione di un'altra persona (Mi piace, commento, nuovo follower,
// scelta del Match) oppure un avviso di TwoSeats (titolo arrivato su un abbonamento, nuova stagione)
class AppNotification {
  final String id;
  final String type; // LIKE, COMMENT, FOLLOW, AVAILABLE, NEW_SEASON, MATCH_PICK
  final String? actorId; // null negli avvisi di TwoSeats
  final String? actorUsername;
  final String? tmdbId;
  final String? mediaType;
  final String? movieTitle;
  final String? logId; // la visione coinvolta (per votare dopo il Match)
  final String? detail; // piattaforma, stagione o persone del Match
  final double? rating; // voto attuale della visione, se c'è
  final bool read;
  final DateTime? createdAt;

  AppNotification({
    required this.id,
    required this.type,
    this.actorId,
    this.actorUsername,
    this.tmdbId,
    this.mediaType,
    this.movieTitle,
    this.logId,
    this.detail,
    this.rating,
    required this.read,
    this.createdAt,
  });

  bool get fromCinemapp => actorId == null;

  factory AppNotification.fromJson(Map<String, dynamic> json) => AppNotification(
        id: json["id"]?.toString() ?? "",
        type: json["type"] as String? ?? "",
        actorId: json["actorId"]?.toString(),
        actorUsername: json["actorUsername"] as String?,
        tmdbId: json["tmdbId"] as String?,
        mediaType: json["mediaType"] as String?,
        movieTitle: json["movieTitle"] as String?,
        logId: json["logId"]?.toString(),
        detail: json["detail"] as String?,
        rating: (json["rating"] as num?)?.toDouble(),
        read: json["read"] as bool? ?? false,
        createdAt: DateTime.tryParse(json["createdAt"] as String? ?? ""),
      );
}

// Tiene aggiornato il numero di notifiche non lette per tutta l'app
class NotificationService {
  static final ValueNotifier<int> unread = ValueNotifier(0);

  static StompClient? _stomp;
  static Timer? _fallback;
  // Collegamento in tempo reale attivo: finché c'è, niente controlli periodici
  static bool _connected = false;

  Future<List<AppNotification>> latest() async {
    final data = await ApiClient.get("/notifications") as List;
    return data.map((n) => AppNotification.fromJson(n as Map<String, dynamic>)).toList();
  }

  Future<void> markAllRead() async {
    await ApiClient.post("/notifications/read-all");
    unread.value = 0;
  }

  static Future<void> refreshCount() async {
    try {
      final data = await ApiClient.get("/notifications/unread-count");
      unread.value = ((data as Map<String, dynamic>)["count"] as num?)?.toInt() ?? 0;
    } catch (_) {
      // Riprovo al prossimo giro
    }
  }

  // Dopo il login: aggiornamenti in tempo reale. Il controllo periodico parte solo se il collegamento
  // è caduto, e ogni 5 minuti: ogni richiesta sveglia il database (Neon), che altrimenti può dormire
  static void start(String userId) {
    stop();
    refreshCount();

    _stomp = StompClient(
      config: StompConfig(
        url: ApiConfig.webSocketUrl,
        // Il server accetta il collegamento solo con il token
        stompConnectHeaders: {"Authorization": "Bearer ${ApiClient.token}"},
        reconnectDelay: const Duration(seconds: 10),
        onConnect: (_) {
          _connected = true;
          // Riconnessi (es. il telefono era in standby): il numero potrebbe essere cambiato nel frattempo
          refreshCount();
          _stomp?.subscribe(
            destination: "/topic/notifications/$userId",
            callback: (frame) {
              final count = int.tryParse(frame.body ?? "");
              if (count != null) unread.value = count;
            },
          );
        },
        onWebSocketError: (dynamic error) {
          _connected = false;
          debugPrint("WebSocket notifiche: $error");
        },
        onWebSocketDone: () => _connected = false,
        onDisconnect: (_) => _connected = false,
      ),
    );
    _stomp!.activate();
    _fallback = Timer.periodic(const Duration(minutes: 5), (_) {
      if (!_connected) refreshCount();
    });
  }

  static void stop() {
    _stomp?.deactivate();
    _stomp = null;
    _fallback?.cancel();
    _fallback = null;
    _connected = false;
    unread.value = 0;
  }
}
