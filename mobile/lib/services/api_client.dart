import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';

// Errore restituito dal backend: "message" è già in italiano e si può mostrare all'utente
class ApiException implements Exception {
  final int statusCode;
  final String message;

  const ApiException(this.statusCode, this.message);

  @override
  String toString() => message;
}

// Unico punto da cui passano le chiamate al backend:
// aggiunge il token di accesso e trasforma gli errori in ApiException
class ApiClient {
  static String? token;

  // Chiamato quando il server rifiuta il token (scaduto o non valido)
  static void Function()? onUnauthorized;

  static Uri uri(String path, [Map<String, String>? query]) {
    final url = Uri.parse("${ApiConfig.baseUrl}$path");
    return query == null ? url : url.replace(queryParameters: query);
  }

  static Map<String, String> get _headers => {
        "Content-Type": "application/json",
        if (token != null) "Authorization": "Bearer $token",
      };

  static Future<dynamic> get(String path, {Map<String, String>? query}) async {
    return _handle(await http.get(uri(path, query), headers: _headers));
  }

  static Future<dynamic> post(String path, {Object? body, Map<String, String>? query}) async {
    return _handle(await http.post(
      uri(path, query),
      headers: _headers,
      body: body == null ? null : jsonEncode(body),
    ));
  }

  static Future<dynamic> put(String path, {Object? body}) async {
    return _handle(await http.put(
      uri(path),
      headers: _headers,
      body: body == null ? null : jsonEncode(body),
    ));
  }

  static Future<dynamic> delete(String path) async {
    return _handle(await http.delete(uri(path), headers: _headers));
  }

  // Invio di un file (es. la foto profilo) come modulo multipart, nel campo "file"
  static Future<dynamic> postFile(String path, List<int> bytes, String filename) async {
    final request = http.MultipartRequest("POST", uri(path))
      ..files.add(http.MultipartFile.fromBytes("file", bytes, filename: filename));
    if (token != null) request.headers["Authorization"] = "Bearer $token";
    return _handle(await http.Response.fromStream(await request.send()));
  }

  static dynamic _handle(http.Response response) {
    final text = utf8.decode(response.bodyBytes);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return text.isEmpty ? null : jsonDecode(text);
    }

    if (response.statusCode == 401 && token != null) {
      onUnauthorized?.call();
    }

    String message = "Qualcosa è andato storto. Riprova tra poco.";
    try {
      final body = jsonDecode(text);
      if (body is Map && body["message"] is String) message = body["message"];
    } catch (_) {
      // Risposta senza JSON: resta il messaggio generico
    }
    throw ApiException(response.statusCode, message);
  }
}
