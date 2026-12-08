import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/invite_service.dart';
import '../services/notification_service.dart';
import '../services/user_service.dart';
import '../widgets/ui/match_icon.dart';
import 'match_lobby_screen.dart';
import 'home_screen.dart';
import 'search_screen.dart';
import 'match_screen.dart';
import 'profile_screen.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  // Schede: 0 Home, 1 Cerca, 2 Match, 3 Profilo
  static const int searchTab = 1;
  static const int matchTab = 2;

  // Per cambiare scheda da una pagina aperta sopra (es. "Scegliete in due" da Stasera)
  static final ValueNotifier<int?> tabRequest = ValueNotifier(null);

  static void openTab(BuildContext context, int tab) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    tabRequest.value = tab;
  }

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;
  // Le schede restano le stesse (con il loro stato) anche passando da telefono a computer
  final GlobalKey _stackKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    // Notifiche in tempo reale finché si è dentro l'app
    final userId = context.read<AuthProvider>().user?["id"]?.toString();
    if (userId != null) NotificationService.start(userId);
    UserService.loadSubscriptions();
    MainScreen.tabRequest.addListener(_onTabRequest);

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

  void _onTabRequest() {
    final tab = MainScreen.tabRequest.value;
    if (tab == null || !mounted) return;
    setState(() => _currentIndex = tab);
    MainScreen.tabRequest.value = null;
  }

  @override
  void dispose() {
    MainScreen.tabRequest.removeListener(_onTabRequest);
    super.dispose();
  }

  static const _destinations = [
    (icon: Icon(Icons.home_outlined), selected: Icon(Icons.home_rounded), label: "Home"),
    (icon: Icon(Icons.search_rounded), selected: Icon(Icons.manage_search_rounded), label: "Cerca"),
    (icon: MatchIcon(), selected: MatchIcon(filled: true), label: "Match"),
    (icon: Icon(Icons.person_outline_rounded), selected: Icon(Icons.person_rounded), label: "Profilo"),
  ];

  final List<Widget> _screens = const [
    HomeScreen(),
    SearchScreen(),
    MatchScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final body = IndexedStack(key: _stackKey, index: _currentIndex, children: _screens);
    final wide = MediaQuery.sizeOf(context).width >= 840;

    // Computer e tablet orizzontali: barra laterale e colonna centrale leggibile, non il telefono stirato
    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _currentIndex,
              onDestinationSelected: (index) => setState(() => _currentIndex = index),
              labelType: NavigationRailLabelType.all,
              groupAlignment: -0.85,
              destinations: [
                for (final d in _destinations)
                  NavigationRailDestination(
                    icon: d.icon,
                    selectedIcon: d.selected,
                    label: Text(d.label),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: body,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) => setState(() => _currentIndex = index),
        destinations: [
          for (final d in _destinations)
            NavigationDestination(icon: d.icon, selectedIcon: d.selected, label: d.label),
        ],
      ),
    );
  }
}
