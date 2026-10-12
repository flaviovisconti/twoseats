import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/auth_provider.dart';
import 'screens/login_screen.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
      ],
      child: MaterialApp(
        title: "Cinemapp",
        debugShowCheckedModeBanner: false,
        // Cinemapp si usa la sera, a luci basse: il tema è solo scuro
        theme: AppTheme.dark(),
        themeMode: ThemeMode.dark,
        home: const LoginScreen(),
      ),
    );
  }
}
