import 'api_client.dart';

class AuthService {
  Future<Map<String, dynamic>> login(String email, String password) async {
    final data = await ApiClient.post(
      "/auth/login",
      body: {"email": email, "password": password},
    );
    return data as Map<String, dynamic>;
  }

  // Crea l'account e il server manda l'email di conferma: si entra solo dopo averla aperta
  Future<void> register(String username, String email, String password) async {
    await ApiClient.post(
      "/auth/register",
      body: {"username": username, "email": email, "password": password},
    );
  }

  Future<void> resendVerification(String email) async {
    await ApiClient.post("/auth/resend-verification", body: {"email": email});
  }

  // "Password dimenticata?": il server risponde sempre allo stesso modo, che l'email esista o no
  Future<void> forgotPassword(String email) async {
    await ApiClient.post("/auth/forgot-password", body: {"email": email});
  }

  // token = il codice del link arrivato per email
  Future<void> resetPassword(String token, String password) async {
    await ApiClient.post("/auth/reset-password", body: {"token": token, "password": password});
  }
}
