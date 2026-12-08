import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/api_config.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/auth_layout.dart';
import '../utils/password_rules.dart';
import '../widgets/ui/common.dart';
import '../widgets/ui/password_field.dart';
import '../providers/auth_provider.dart';
import 'check_email_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _isLoading = false;
  String? _errorMessage;

  Future<void> _handleRegister() async {
    final problem = passwordProblem(_passwordController.text, _confirmController.text);
    if (problem != null) {
      setState(() => _errorMessage = problem);
      return;
    }
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final email = _emailController.text.trim();
      await context.read<AuthProvider>().register(
            _usernameController.text.trim(),
            email,
            _passwordController.text,
          );

      if (mounted) {
        // Si entra dopo aver confermato l'email; niente freccia per tornare alla registrazione
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => CheckEmailScreen(email: email)),
          (route) => false,
        );
      }
    } catch (e) {
      setState(() {
        _errorMessage = friendlyError(e);
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      showBack: true,
      title: "Crea il tuo account",
      subtitle: "Ti servono solo uno username, la tua email e una password.",
      children: [
        TextField(
          controller: _usernameController,
          autofillHints: _webSafe(const [AutofillHints.newUsername]),
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: "Username",
            helperText: "Da 3 a 30 caratteri: è il nome che vedranno gli altri",
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          autofillHints: _webSafe(const [AutofillHints.email]),
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(labelText: "Email"),
        ),
        const SizedBox(height: 16),
        PasswordField(
          controller: _passwordController,
          helperText: "Almeno 8 caratteri",
          autofillHints: _webSafe(const [AutofillHints.newPassword]),
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),
        PasswordField(
          controller: _confirmController,
          label: "Ripeti la password",
          errorText: confirmFieldError(_passwordController.text, _confirmController.text),
          textInputAction: TextInputAction.done,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _handleRegister(),
        ),
        const SizedBox(height: 24),
        if (_errorMessage != null) FormErrorText(_errorMessage!),
        LoadingFilledButton(
          label: "Registrati",
          isLoading: _isLoading,
          onPressed: _handleRegister,
        ),
        const SizedBox(height: 16),
        // Cosa sarà visibile, detto prima di creare l'account
        const Text(
          "Gli altri vedranno il tuo username, la foto se la aggiungi, il diario e le recensioni. L'email resta privata.",
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textMuted, fontSize: 13, height: 1.4),
        ),
        TextButton(
          onPressed: () => launchUrl(
            Uri.parse("${ApiConfig.webAppUrl}/privacy.html"),
            mode: LaunchMode.externalApplication,
          ),
          child: const Text("Leggi l'informativa sulla privacy"),
        ),
      ],
    );
  }
}

// Sul web la compilazione automatica crea un modulo nascosto che, nei browser dei telefoni,
// può impedire alla tastiera di aprirsi: la uso solo nelle app installate
List<String>? _webSafe(List<String> hints) => kIsWeb ? null : hints;
