import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../widgets/ui/auth_layout.dart';
import '../widgets/ui/common.dart';
import '../providers/auth_provider.dart';
import 'onboarding_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLoading = false;
  String? _errorMessage;

  Future<void> _handleRegister() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final success = await context.read<AuthProvider>().register(
            _usernameController.text.trim(),
            _emailController.text.trim(),
            _passwordController.text,
          );

      if (success && mounted) {
        // Si riparte da zero: niente freccia per tornare alla registrazione
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const OnboardingScreen()),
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
        TextField(
          controller: _passwordController,
          obscureText: true,
          autofillHints: _webSafe(const [AutofillHints.newPassword]),
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _handleRegister(),
          decoration: const InputDecoration(
            labelText: "Password",
            helperText: "Almeno 8 caratteri",
          ),
        ),
        const SizedBox(height: 24),
        if (_errorMessage != null) FormErrorText(_errorMessage!),
        LoadingFilledButton(
          label: "Registrati",
          isLoading: _isLoading,
          onPressed: _handleRegister,
        ),
      ],
    );
  }
}

// Sul web la compilazione automatica crea un modulo nascosto che, nei browser dei telefoni,
// può impedire alla tastiera di aprirsi: la uso solo nelle app installate
List<String>? _webSafe(List<String> hints) => kIsWeb ? null : hints;
