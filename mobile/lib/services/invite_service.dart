// Invito a una stanza del Match arrivato da un link (versione web: "...?stanza=482913").
// Resta in memoria finché l'utente non è dentro l'app, anche se prima deve accedere
class InviteService {
  static String? pendingRoomCode;

  // Da chiamare all'avvio: legge il codice dall'indirizzo della pagina, se c'è
  static void readFromUrl() {
    final code = Uri.base.queryParameters["stanza"];
    if (code != null && RegExp(r"^\d{6}$").hasMatch(code)) pendingRoomCode = code;
  }

  static String? take() {
    final code = pendingRoomCode;
    pendingRoomCode = null;
    return code;
  }
}
