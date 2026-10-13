import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/api_client.dart';
import '../services/email_link_service.dart';
import '../services/user_service.dart';
import '../widgets/ui/auth_layout.dart';
import '../widgets/ui/common.dart';
import '../widgets/ui/password_field.dart';
import 'check_email_screen.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';
import 'main_screen.dart';
import 'onboarding_screen.dart';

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
  // Password giusta ma email non ancora confermata: propongo di rimandare il link
  bool _needsVerification = false;

  @override
  void initState() {
    super.initState();
    // Arrivati dal link di conferma: dico com'è andata
    final message = EmailLinkService.takeVerificationMessage();
    if (message != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      });
    }
  }

  Future<void> _handleLogin() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _needsVerification = false;
    });

    try {
      final success = await context.read<AuthProvider>().login(
            _emailController.text.trim(),
            _passwordController.text,
          );

      if (!success || !mounted) return;
      // Primo accesso dopo la conferma dell'email: prima i gusti (generi e abbonamenti)
      final firstTime = await _neverOnboarded();
      if (!mounted) return;
      // La pagina diventa l'unica: niente freccia che riporta al login
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => firstTime ? const OnboardingScreen() : const MainScreen()),
        (route) => false,
      );
    } catch (e) {
      setState(() {
        _errorMessage = friendlyError(e);
        _needsVerification = e is ApiException && e.statusCode == 403;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // L'onboarding chiede almeno un genere: senza generi salvati non è mai stato fatto
  Future<bool> _neverOnboarded() async {
    try {
      final prefs = await UserService().getPreferences();
      return prefs.genreIds.isEmpty && prefs.liked.isEmpty && prefs.providerIds.isEmpty;
    } catch (_) {
      return false;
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
        PasswordField(
          controller: _passwordController,
          autofillHints: _webSafe(const [AutofillHints.password]),
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _handleLogin(),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ForgotPasswordScreen(initialEmail: _emailController.text.trim()),
              ),
            ),
            child: const Text("Password dimenticata?"),
          ),
        ),
        const SizedBox(height: 8),
        if (_errorMessage != null) FormErrorText(_errorMessage!),
        if (_needsVerification) ...[
          OutlinedButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => CheckEmailScreen(email: _emailController.text.trim())),
            ),
            child: const Text("Non hai ricevuto l'email? Mandala di nuovo"),
          ),
          const SizedBox(height: 12),
        ],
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
