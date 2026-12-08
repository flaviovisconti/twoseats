import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../theme/app_theme.dart';
import 'user_profile_screen.dart';

// Tab "Profilo": mostra il profilo dell'utente che ha fatto il login
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final userId = context.read<AuthProvider>().user?["id"]?.toString();

    if (userId == null) {
      return const Scaffold(
        body: Center(
          child: Text(
            "Effettua il login per vedere il tuo profilo",
            style: TextStyle(color: AppColors.textFaint),
          ),
        ),
      );
    }

    return UserProfileScreen(userId: userId);
  }
}
