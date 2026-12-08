import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/auth_layout.dart';
import '../widgets/ui/common.dart';

// "Password dimenticata?": chiede l'email e manda il link per sceglierne una nuova
class ForgotPasswordScreen extends StatefulWidget {
  final String initialEmail;

  const ForgotPasswordScreen({super.key, this.initialEmail = ""});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  late final TextEditingController _email = TextEditingController(text: widget.initialEmail);
  bool _sending = false;
  bool _sent = false;
  String? _error;

  Future<void> _send() async {
    final email = _email.text.trim();
    if (!email.contains("@")) {
      setState(() => _error = "Scrivi l'email con cui ti sei registrato.");
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await AuthService().forgotPassword(email);
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_sent) {
      return AuthLayout(
        showBack: true,
        title: "Controlla la posta",
        subtitle: "Se ${_email.text.trim()} è registrata su TwoSeats, ti è arrivato un link per scegliere "
            "una nuova password. Vale un'ora.",
        children: [
          const Text(
            "Non la trovi? Guarda nello spam o nella cartella Promozioni.",
            style: TextStyle(color: AppColors.textFaint, height: 1.45),
          ),
          const SizedBox(height: 24),
          LoadingFilledButton(
            label: "Torna all'accesso",
            isLoading: false,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      );
    }
    return AuthLayout(
      showBack: true,
      title: "Password dimenticata?",
      subtitle: "Scrivi la tua email: ti mandiamo un link per sceglierne una nuova.",
      children: [
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autofillHints: kIsWeb ? null : const [AutofillHints.email],
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _send(),
          decoration: const InputDecoration(labelText: "Email"),
        ),
        const SizedBox(height: 24),
        if (_error != null) FormErrorText(_error!),
        LoadingFilledButton(label: "Mandami il link", isLoading: _sending, onPressed: _send),
      ],
    );
  }
}
