import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';

class AuthProvider extends ChangeNotifier {
  static const String _storageKey = "cinemapp_session";

  final AuthService _authService = AuthService();

  Map<String, dynamic>? _user;
  String? _token;
  bool _isLoading = false;

  Map<String, dynamic>? get user => _user;
  String? get token => _token;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _token != null;

  // All'avvio: se c'è una sessione salvata si entra senza rifare il login
  Future<bool> restoreSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null) return false;

      final data = jsonDecode(raw) as Map<String, dynamic>;
      _setSession(data);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> login(String email, String password) async {
    return _authenticate(() => _authService.login(email, password));
  }

  // Non fa entrare: prima va confermata l'email
  Future<void> register(String username, String email, String password) async {
    await _authService.register(username, email, password);
  }

  Future<bool> _authenticate(Future<Map<String, dynamic>> Function() call) async {
    _isLoading = true;
    notifyListeners();

    try {
      final result = await call();
      _setSession(result);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(result));
      return true;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void _setSession(Map<String, dynamic> data) {
    _token = data["token"] as String?;
    _user = {
      "id": data["id"],
      "username": data["username"],
      "email": data["email"],
    };
    ApiClient.token = _token;
  }

  // Nuovo token (dopo il cambio password): gli altri dispositivi escono, questo resta dentro
  Future<void> replaceToken(String token) async {
    _token = token;
    ApiClient.token = token;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode({..._user ?? {}, "token": token}));
    notifyListeners();
  }

  Future<void> logout() async {
    _user = null;
    _token = null;
    ApiClient.token = null;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }
}
