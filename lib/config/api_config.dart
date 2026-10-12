import 'package:flutter/foundation.dart' show kIsWeb;

// Indirizzi del backend e dell'app web, in un solo posto.
//
// Versione web: il backend serve anche l'app, quindi le API sono sullo stesso indirizzo
// della pagina (http o https, rete di casa o tunnel): non serve configurare niente.
//
// App installate, o web servito da un'altra parte (flutter run): l'indirizzo si passa così
//   flutter run --dart-define=API_HOST=192.168.1.50:8080
//   flutter build ios --dart-define=API_HOST=abc.trycloudflare.com --dart-define=API_SECURE=true
// Su un emulatore Android il Mac si raggiunge con 10.0.2.2:8080.
class ApiConfig {
  static const String _hostOverride = String.fromEnvironment("API_HOST");
  static const bool _secureOverride = bool.fromEnvironment("API_SECURE");
  static const String _webUrlOverride = String.fromEnvironment("WEB_URL");

  static const String _defaultHost = "192.168.1.194:8080";

  // Web servito dal backend: stesso indirizzo della pagina
  static bool get _sameOrigin => kIsWeb && _hostOverride.isEmpty;

  static String get host => _sameOrigin
      ? Uri.base.authority
      : (_hostOverride.isNotEmpty ? _hostOverride : _defaultHost);

  // HTTPS quando la pagina è in HTTPS (es. dietro un tunnel) o quando lo si chiede
  static bool get secure => _sameOrigin ? Uri.base.scheme == "https" : _secureOverride;

  static String get baseUrl => "${secure ? "https" : "http"}://$host/api";
  static String get webSocketUrl => "${secure ? "wss" : "ws"}://$host/ws-match/websocket";

  // Dove gira la versione web: i link d'invito al Match e l'informativa aprono questa pagina
  static String get webAppUrl {
    if (_webUrlOverride.isNotEmpty) return _webUrlOverride;
    if (kIsWeb) return Uri.base.origin;
    return "${secure ? "https" : "http"}://$host";
  }

  static String inviteLink(String roomCode) => "$webAppUrl/?stanza=$roomCode";
}
