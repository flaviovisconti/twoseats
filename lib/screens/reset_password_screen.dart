import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/auth_service.dart';
import '../utils/password_rules.dart';
import '../widgets/ui/auth_layout.dart';
import '../widgets/ui/common.dart';
import '../widgets/ui/password_field.dart';
import 'login_screen.dart';

// Aperta dal link dell'email di recupero: si sceglie la nuova password, scritta due volte
class ResetPasswordScreen extends StatefulWidget {
  final String token;

  const ResetPasswordScreen({super.key, required this.token});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    final problem = passwordProblem(_password.text, _confirm.text);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await AuthService().resetPassword(widget.token, _password.text);
      if (!mounted) return;
      // Il server ha fatto uscire tutti i dispositivi: tolgo anche la sessione salvata qui
      await context.read<AuthProvider>().logout();
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
      messenger.showSnackBar(const SnackBar(content: Text("Password cambiata: accedi con quella nuova.")));
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: "Nuova password",
      subtitle: "Scegli la nuova password e scrivila due volte. Usciremo da tutti i dispositivi "
          "in cui avevi fatto l'accesso.",
      children: [
        PasswordField(
          controller: _password,
          label: "Nuova password",
          helperText: "Almeno 8 caratteri",
          autofillHints: kIsWeb ? null : const [AutofillHints.newPassword],
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),
        PasswordField(
          controller: _confirm,
          label: "Ripeti la password",
          errorText: confirmFieldError(_password.text, _confirm.text),
          textInputAction: TextInputAction.done,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _save(),
        ),
        const SizedBox(height: 24),
        if (_error != null) FormErrorText(_error!),
        LoadingFilledButton(label: "Salva la password", isLoading: _saving, onPressed: _save),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () => Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (_) => const LoginScreen()),
            (route) => false,
          ),
          child: const Text("Torna all'accesso"),
        ),
      ],
    );
  }
}
