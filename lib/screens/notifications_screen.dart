import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/movie_service.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../utils/time_ago.dart';
import '../widgets/review_bottom_sheet.dart';
import '../widgets/ui/common.dart';
import 'movie_details_screen.dart';
import 'user_profile_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final NotificationService _service = NotificationService();
  late Future<List<AppNotification>> _future = _load();

  // Carica e segna tutto come letto: le non lette restano evidenziate finché la pagina è aperta
  Future<List<AppNotification>> _load() async {
    final list = await _service.latest();
    if (list.any((n) => !n.read)) {
      _service.markAllRead().catchError((_) {});
    }
    return list;
  }

  Future<void> _refresh() async {
    final future = _load();
    setState(() => _future = future);
    try {
      await future;
    } catch (_) {
      // L'errore viene già mostrato dal FutureBuilder
    }
  }

  String _text(AppNotification n) {
    final title = n.movieTitle ?? "un titolo";
    switch (n.type) {
      case "LIKE":
        return "ha messo Mi piace alla tua recensione di $title";
      case "COMMENT":
        return "ha commentato la tua recensione di $title";
      case "FOLLOW":
        return "ha iniziato a seguirti";
      case "AVAILABLE":
        return "$title, dalla tua lista Da vedere, è ora incluso in ${n.detail ?? "un tuo abbonamento"}.";
      case "NEW_SEASON":
        return "È uscita la ${(n.detail ?? "nuova stagione").toLowerCase()} di $title.";
      case "MATCH_PICK":
        final chosen = _byMe(n) ? "Avete scelto $title nel Match." : "ha scelto $title nel Match.";
        return n.rating == null ? "$chosen Dopo la visione, dagli un voto." : chosen;
      default:
        return "";
    }
  }

  // La scelta del Match arriva anche a chi l'ha fatta
  bool _byMe(AppNotification n) =>
      n.actorId != null && n.actorId == context.read<AuthProvider>().user?["id"]?.toString();

  IconData _icon(String type) {
    switch (type) {
      case "LIKE":
        return Icons.favorite_rounded;
      case "COMMENT":
        return Icons.chat_bubble_rounded;
      case "AVAILABLE":
        return Icons.play_circle_rounded;
      case "NEW_SEASON":
        return Icons.new_releases_rounded;
      case "MATCH_PICK":
        return Icons.local_movies_rounded;
      default:
        return Icons.person_add_alt_1_rounded;
    }
  }

  Future<void> _open(AppNotification n) async {
    // Scelta del Match ancora da votare: si apre direttamente il voto
    if (n.type == "MATCH_PICK" && n.rating == null && n.logId != null) {
      final saved = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        builder: (_) => ReviewBottomSheet(
          tmdbId: n.tmdbId ?? "",
          mediaType: n.mediaType ?? "movie",
          movieTitle: n.movieTitle ?? "",
          logId: n.logId,
        ),
      );
      if (saved == true) _refresh();
      return;
    }
    if ((n.type == "FOLLOW" || n.tmdbId == null) && n.actorId != null) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => UserProfileScreen(userId: n.actorId!, initialUsername: n.actorUsername),
        ),
      );
      return;
    }
    if (n.tmdbId == null) return;
    try {
      final movie = await MovieService().getMedia(n.mediaType ?? "movie", n.tmdbId!);
      if (!mounted) return;
      Navigator.push(context, MaterialPageRoute(builder: (_) => MovieDetailsScreen(movie: movie)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Notifiche")),
      body: FutureBuilder<List<AppNotification>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _scrollable(MessageState(
              icon: Icons.cloud_off_rounded,
              title: "Notifiche non disponibili",
              message: friendlyError(snapshot.error!),
              actionLabel: "Riprova",
              onAction: _refresh,
              isError: true,
            ));
          }

          final list = snapshot.data ?? [];
          if (list.isEmpty) {
            return _scrollable(const MessageState(
              icon: Icons.notifications_none_rounded,
              title: "Nessuna notifica",
              message: "Qui vedrai Mi piace, commenti e nuovi follower, i titoli della tua lista che arrivano "
                  "sui tuoi abbonamenti e le nuove stagioni delle serie che segui.",
            ));
          }

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: list.length,
              itemBuilder: (context, index) {
                final n = list[index];
                return Material(
                  color: n.read ? Colors.transparent : AppColors.accent.withOpacity(0.07),
                  child: ListTile(
                    onTap: () => _open(n),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    leading: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        n.fromCinemapp
                            ? Container(
                                width: 42,
                                height: 42,
                                decoration: const BoxDecoration(
                                  color: AppColors.surfaceHighest,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.movie_filter_rounded, color: AppColors.accent, size: 22),
                              )
                            : UserAvatar(username: n.actorUsername ?? "", size: 42),
                        Positioned(
                          right: -4,
                          bottom: -4,
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: const BoxDecoration(
                              color: AppColors.background,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(_icon(n.type), size: 14, color: AppColors.accent),
                          ),
                        ),
                      ],
                    ),
                    title: Text.rich(
                      TextSpan(children: [
                        if (!n.fromCinemapp && !_byMe(n))
                          TextSpan(
                            text: "${n.actorUsername} ",
                            style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                          ),
                        TextSpan(text: _text(n), style: const TextStyle(color: AppColors.textBody)),
                      ]),
                    ),
                    subtitle: Text(
                      timeAgo(n.createdAt),
                      style: const TextStyle(color: AppColors.textFaint, fontSize: 12),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _scrollable(Widget child) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}
