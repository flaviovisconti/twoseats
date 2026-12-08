import 'package:flutter/material.dart';
import '../services/user_service.dart';
import '../widgets/ui/common.dart';

// Le persone bloccate, con "Sblocca"
class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  final UserService _service = UserService();
  late Future<List<UserSummary>> _future = _service.blocked();

  Future<void> _unblock(UserSummary user) async {
    try {
      await _service.unblock(user.id);
      if (!mounted) return;
      setState(() => _future = _service.blocked());
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("${user.username} non è più bloccato.")));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Utenti bloccati")),
      body: FutureBuilder<List<UserSummary>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: MessageState(
                icon: Icons.cloud_off_rounded,
                title: "Elenco non disponibile",
                message: friendlyError(snapshot.error!),
                actionLabel: "Riprova",
                onAction: () => setState(() => _future = _service.blocked()),
                isError: true,
              ),
            );
          }
          final users = snapshot.data ?? [];
          if (users.isEmpty) {
            return const Center(
              child: MessageState(
                icon: Icons.block_rounded,
                title: "Nessun utente bloccato",
                message: "Puoi bloccare qualcuno dal suo profilo o dal menu di una recensione o di un commento.",
              ),
            );
          }
          return ListView.builder(
            itemCount: users.length,
            itemBuilder: (context, index) {
              final user = users[index];
              return ListTile(
                leading: UserAvatar(username: user.username, size: 40, userId: user.id, avatarVersion: user.avatarVersion),
                title: Text(user.username),
                trailing: OutlinedButton(onPressed: () => _unblock(user), child: const Text("Sblocca")),
              );
            },
          );
        },
      ),
    );
  }
}
