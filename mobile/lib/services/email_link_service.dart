// Link arrivati per email e aperti nella versione web:
//   "...?reset=CODICE"          → scegliere una nuova password
//   "...?email=confermata"      → account confermato (ci arriva il server dopo il link di conferma)
//   "...?email=link-non-valido" → link di conferma scaduto o già usato
class EmailLinkService {
  static String? resetToken;
  static String? verificationResult;

  // Da chiamare all'avvio, come per gli inviti al Match
  static void readFromUrl() {
    final params = Uri.base.queryParameters;
    final token = params["reset"];
    if (token != null && token.length >= 20) resetToken = token;
    verificationResult = params["email"];
  }

  // Messaggio da mostrare una volta sola, oppure null
  static String? takeVerificationMessage() {
    final result = verificationResult;
    verificationResult = null;
    return switch (result) {
      "confermata" => "Email confermata! Ora puoi accedere.",
      "link-non-valido" => "Il link di conferma è scaduto o è già stato usato. Accedi per riceverne uno nuovo.",
      _ => null,
    };
  }
}
