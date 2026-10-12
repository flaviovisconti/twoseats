import 'api_client.dart';

class AuthService {
  Future<Map<String, dynamic>> login(String email, String password) async {
    final data = await ApiClient.post(
      "/auth/login",
      body: {"email": email, "password": password},
    );
    return data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> register(
      String username, String email, String password) async {
    final data = await ApiClient.post(
      "/auth/register",
      body: {"username": username, "email": email, "password": password},
    );
    return data as Map<String, dynamic>;
  }
}
