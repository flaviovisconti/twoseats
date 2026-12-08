import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../utils/reload/reload_stub.dart' if (dart.library.html) '../utils/reload/reload_web.dart';

// Versione web: se dopo l'apertura è stata pubblicata una versione nuova, lo dice e propone di aggiornare.
// Ogni pubblicazione ha un codice (BUILD_ID, passato a "flutter build web") scritto anche in build_id.txt:
// se quello sul server è diverso da quello dell'app aperta, c'è una versione nuova
class UpdateChecker with WidgetsBindingObserver {
  static const String buildId = String.fromEnvironment("BUILD_ID");
  static const Duration _every = Duration(minutes: 30);

  static UpdateChecker? _instance;

  final GlobalKey<ScaffoldMessengerState> _messenger;
  bool _shown = false;

  UpdateChecker._(this._messenger);

  static void start(GlobalKey<ScaffoldMessengerState> messenger) {
    if (!kIsWeb || buildId.isEmpty || _instance != null) return;
    final checker = UpdateChecker._(messenger);
    _instance = checker;
    WidgetsBinding.instance.addObserver(checker);
    Timer.periodic(_every, (_) => checker._check());
  }

  // Quando si torna sulla scheda (es. dopo ore) controllo subito
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    if (_shown) return;
    try {
      final url = Uri.base.resolve("/build_id.txt?t=${DateTime.now().millisecondsSinceEpoch}");
      final response = await http.get(url).timeout(const Duration(seconds: 10));
      final latest = response.body.trim();
      if (response.statusCode == 200 && latest.isNotEmpty && latest != buildId) _show();
    } catch (_) {
      // Niente rete: riprovo al prossimo giro
    }
  }

  void _show() {
    _shown = true;
    _messenger.currentState?.showSnackBar(
      const SnackBar(
        content: Text("È disponibile una nuova versione di TwoSeats."),
        duration: Duration(days: 1),
        action: SnackBarAction(label: "Aggiorna", onPressed: reloadPage),
      ),
    );
  }
}
