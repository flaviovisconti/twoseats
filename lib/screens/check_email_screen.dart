import 'dart:async';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/auth_layout.dart';
import '../widgets/ui/common.dart';
import 'login_screen.dart';

// Dopo la registrazione (o un accesso con l'email non ancora confermata):
// spiega di aprire il link e permette di farselo mandare di nuovo
class CheckEmailScreen extends StatefulWidget {
  final String email;

  const CheckEmailScreen({super.key, required this.email});

  @override
  State<CheckEmailScreen> createState() => _CheckEmailScreenState();
}

class _CheckEmailScreenState extends State<CheckEmailScreen> {
  // Attesa tra un invio e l'altro, per non mandare email a raffica
  static const int _cooldown = 60;
  int _wait = 0;
  Timer? _timer;
  bool _sending = false;

  Future<void> _resend() async {
    setState(() => _sending = true);
    try {
      await AuthService().resendVerification(widget.email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Fatto: controlla di nuovo la posta, anche nello spam.")),
      );
      _startCooldown();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _startCooldown() {
    setState(() => _wait = _cooldown);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _wait--);
      if (_wait <= 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: "Controlla la posta",
      subtitle: "Ti abbiamo mandato un link a ${widget.email}. Aprilo per confermare l'account, "
          "poi torna qui e accedi.",
      children: [
        const Text(
          "Non la trovi? Guarda nello spam o nella cartella Promozioni. Il link vale 24 ore.",
          style: TextStyle(color: AppColors.textFaint, height: 1.45),
        ),
        const SizedBox(height: 24),
        LoadingFilledButton(
          label: "Ho confermato, accedi",
          isLoading: false,
          onPressed: () => Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (_) => const LoginScreen()),
            (route) => false,
          ),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: _sending || _wait > 0 ? null : _resend,
          child: Text(_wait > 0 ? "Mandamela di nuovo tra $_wait s" : "Mandamela di nuovo"),
        ),
      ],
    );
  }
}
