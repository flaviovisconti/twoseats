import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'providers/auth_provider.dart';
import 'screens/login_screen.dart';
import 'screens/main_screen.dart';
import 'screens/reset_password_screen.dart';
import 'services/api_client.dart';
import 'services/email_link_service.dart';
import 'services/invite_service.dart';
import 'services/notification_service.dart';
import 'services/update_checker.dart';
import 'services/user_service.dart';
import 'theme/app_theme.dart';

// Serve per tornare al login da qualsiasi punto quando la sessione scade
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<ScaffoldMessengerState> messengerKey = GlobalKey<ScaffoldMessengerState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // I caratteri sono inclusi negli asset: niente download all'avvio
  GoogleFonts.config.allowRuntimeFetching = false;
  // Link d'invito al Match ("...?stanza=482913"): vale anche se prima bisogna accedere
  InviteService.readFromUrl();
  // Link delle email: nuova password o esito della conferma dell'account
  EmailLinkService.readFromUrl();

  final auth = AuthProvider();
  final loggedIn = await auth.restoreSession();

  // Token scaduto o non valido: si esce e si torna al login
  ApiClient.onUnauthorized = () async {
    NotificationService.stop();
    UserService.subscriptions.value = null;
    await auth.logout();
    navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
    messengerKey.currentState?.showSnackBar(
      const SnackBar(content: Text("Sessione scaduta: accedi di nuovo.")),
    );
  };

  runApp(MyApp(auth: auth, loggedIn: loggedIn));
  // Versione web: avvisa quando è stata pubblicata una versione nuova
  UpdateChecker.start(messengerKey);
}

class MyApp extends StatelessWidget {
  final AuthProvider auth;
  final bool loggedIn;

  const MyApp({super.key, required this.auth, required this.loggedIn});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: auth,
      child: MaterialApp(
        title: "TwoSeats",
        debugShowCheckedModeBanner: false,
        navigatorKey: navigatorKey,
        scaffoldMessengerKey: messengerKey,
        // TwoSeats si usa la sera, a luci basse: il tema è solo scuro
        theme: AppTheme.dark(),
        themeMode: ThemeMode.dark,
        home: EmailLinkService.resetToken != null
            ? ResetPasswordScreen(token: EmailLinkService.resetToken!)
            : loggedIn
                ? const MainScreen()
                : const LoginScreen(),
      ),
    );
  }
}
