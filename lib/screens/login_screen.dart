import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../widgets/ui/auth_layout.dart';
import '../widgets/ui/common.dart';
import 'register_screen.dart';
import 'main_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLoading = false;
  String? _errorMessage;

  Future<void> _handleLogin() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final success = await context.read<AuthProvider>().login(
            _emailController.text.trim(),
            _passwordController.text,
          );

      if (success && mounted) {
        // La Home diventa l'unica pagina: niente freccia che riporta al login
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const MainScreen()),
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
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: "TwoSeats",
      subtitle: "Il diario dei tuoi film e le serate da scegliere insieme.",
      children: [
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
          autofillHints: _webSafe(const [AutofillHints.password]),
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _handleLogin(),
          decoration: const InputDecoration(labelText: "Password"),
        ),
        const SizedBox(height: 24),
        if (_errorMessage != null) FormErrorText(_errorMessage!),
        LoadingFilledButton(
          label: "Accedi",
          isLoading: _isLoading,
          onPressed: _handleLogin,
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const RegisterScreen()),
            );
          },
          child: const Text("Non hai un account? Registrati"),
        ),
      ],
    );
  }
}

// Sul web la compilazione automatica crea un modulo nascosto che, nei browser dei telefoni,
// può impedire alla tastiera di aprirsi: la uso solo nelle app installate
List<String>? _webSafe(List<String> hints) => kIsWeb ? null : hints;
