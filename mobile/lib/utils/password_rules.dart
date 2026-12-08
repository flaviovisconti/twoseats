// Regole della password, uguali per registrazione, cambio e recupero.
// Restituisce il problema da mostrare, oppure null se va bene
String? passwordProblem(String password, String confirm) {
  if (password.length < 8) return "La password deve avere almeno 8 caratteri.";
  if (password != confirm) return "Le due password non sono uguali.";
  return null;
}

// Errore da mostrare sotto il campo "Ripeti la password" mentre si scrive
String? confirmFieldError(String password, String confirm) =>
    confirm.isNotEmpty && password != confirm ? "Non è uguale alla password" : null;
