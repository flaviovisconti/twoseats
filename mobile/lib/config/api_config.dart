import 'package:flutter/foundation.dart' show kIsWeb;

// Indirizzi del backend e dell'app web, in un solo posto.
//
// Versione web: il backend serve anche l'app, quindi le API sono sullo stesso indirizzo
// della pagina (http o https, rete di casa o tunnel): non serve configurare niente.
//
// App installate: di base usano il server vero, https://twoseatsapp.com.
// Per provarle con il backend sul Mac si passa l'indirizzo (in chiaro, solo nelle build di debug):
//   flutter run --dart-define=API_HOST=192.168.1.50:8080
// Su un emulatore Android il Mac si raggiunge con 10.0.2.2:8080.
// Con un altro server in https: --dart-define=API_HOST=... --dart-define=API_SECURE=true
class ApiConfig {
  static const String _hostOverride = String.fromEnvironment("API_HOST");
  static const bool _secureOverride = bool.fromEnvironment("API_SECURE");
  static const String _webUrlOverride = String.fromEnvironment("WEB_URL");

  static const String _defaultHost = "twoseatsapp.com";

  // Web servito dal backend: stesso indirizzo della pagina
  static bool get _sameOrigin => kIsWeb && _hostOverride.isEmpty;

  static String get host => _sameOrigin
      ? Uri.base.authority
      : (_hostOverride.isNotEmpty ? _hostOverride : _defaultHost);

  // HTTPS quando la pagina è in HTTPS, con il server vero, o quando lo si chiede
  static bool get secure {
    if (_sameOrigin) return Uri.base.scheme == "https";
    return _hostOverride.isEmpty || _secureOverride;
  }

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
