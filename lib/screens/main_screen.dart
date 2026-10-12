import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/invite_service.dart';
import '../services/notification_service.dart';
import '../services/user_service.dart';
import 'match_lobby_screen.dart';
import 'home_screen.dart';
import 'search_screen.dart';
import 'match_screen.dart';
import 'profile_screen.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    // Notifiche in tempo reale finché si è dentro l'app
    final userId = context.read<AuthProvider>().user?["id"]?.toString();
    if (userId != null) NotificationService.start(userId);
    UserService.loadSubscriptions();

    // Aperta da un link d'invito al Match: si entra subito nella stanza
    final invite = InviteService.take();
    if (invite != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() => _currentIndex = 2);
        openRoom(context, invite);
      });
    }
  }

  final List<Widget> _screens = const [
    HomeScreen(),
    SearchScreen(),
    MatchScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() => _currentIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: "Home",
          ),
          NavigationDestination(
            icon: Icon(Icons.search_rounded),
            selectedIcon: Icon(Icons.manage_search_rounded),
            label: "Cerca",
          ),
          NavigationDestination(
            icon: Icon(Icons.local_movies_outlined),
            selectedIcon: Icon(Icons.local_movies_rounded),
            label: "Match",
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: "Profilo",
          ),
        ],
      ),
    );
  }
}
