// Indirizzi del backend e dell'app web, in un solo posto.
// Si cambiano senza toccare il codice avviando l'app con:
//   flutter run --dart-define=API_HOST=192.168.1.50:8080
// Su un emulatore Android il Mac si raggiunge con 10.0.2.2:8080.
class ApiConfig {
  static const String host = String.fromEnvironment(
    "API_HOST",
    defaultValue: "192.168.1.194:8080",
  );

  static const String baseUrl = "http://$host/api";
  static const String webSocketUrl = "ws://$host/ws-match/websocket";

  // Dove gira la versione web: i link d'invito al Match aprono questa pagina.
  //   flutter build web --dart-define=WEB_URL=https://cinemapp.example.it
  static const String webAppUrl = String.fromEnvironment(
    "WEB_URL",
    defaultValue: "http://192.168.1.194:5056",
  );

  static String inviteLink(String roomCode) => "$webAppUrl/?stanza=$roomCode";
}
