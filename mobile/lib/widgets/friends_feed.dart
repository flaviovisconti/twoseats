import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/api_config.dart';
import '../models/feed_post.dart';
import '../screens/main_screen.dart';
import '../services/social_service.dart';
import '../theme/app_theme.dart';
import 'feed_post_card.dart';
import 'ui/common.dart';
import 'ui/skeleton.dart';

// Feed "Amici" del proprio profilo: cosa hanno guardato le persone che segui, dalla visione più recente.
// Sta dentro la lista del profilo, quindi non scorre da sé: mostra una pagina e "Altre visioni"
class FriendsFeed extends StatefulWidget {
  const FriendsFeed({super.key});

  @override
  State<FriendsFeed> createState() => FriendsFeedState();
}

class FriendsFeedState extends State<FriendsFeed> {
  final SocialService _service = SocialService();
  final List<FeedPost> _posts = [];
  int _following = 0;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    reload();
  }

  // Chiamato anche dal profilo quando si trascina giù per aggiornare
  Future<void> reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await _service.getFriendsFeed();
      if (!mounted) return;
      setState(() {
        _posts
          ..clear()
          ..addAll(page.posts);
        _following = page.following;
        _hasMore = page.hasMore;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = friendlyError(e);
      });
    }
  }

  Future<void> _loadMore() async {
    final last = _posts.isEmpty ? null : _posts.last.createdAt;
    if (last == null) return;
    setState(() => _loadingMore = true);
    try {
      final page = await _service.getFriendsFeed(before: last);
      if (!mounted) return;
      setState(() {
        final known = _posts.map((p) => p.logId).toSet();
        _posts.addAll(page.posts.where((p) => !known.contains(p.logId)));
        _hasMore = page.hasMore;
      });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Column(
        children: [
          for (var i = 0; i < 3; i++)
            const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: Skeleton(height: 168, radius: AppRadius.card),
            ),
        ],
      );
    }
    if (_error != null) {
      return MessageState(
        icon: Icons.cloud_off_rounded,
        title: "Feed non disponibile",
        message: _error,
        actionLabel: "Riprova",
        onAction: reload,
        isError: true,
      );
    }
    if (_posts.isEmpty) {
      return _InviteFriends(followsSomeone: _following > 0);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final post in _posts)
          FeedPostCard(key: ValueKey(post.logId), post: post, showFollowBadge: false, onChanged: reload),
        if (_hasMore)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: OutlinedButton(
              onPressed: _loadingMore ? null : _loadMore,
              child: _loadingMore
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2))
                  : const Text("Altre visioni"),
            ),
          ),
      ],
    );
  }
}

// Feed vuoto: il feed ha senso con gli amici veri, quindi l'invito a portarli
class _InviteFriends extends StatelessWidget {
  final bool followsSomeone;

  const _InviteFriends({required this.followsSomeone});

  static String get _link => ApiConfig.webAppUrl;

  void _whatsApp() {
    final text = "Tengo il diario dei miei film su TwoSeats e la sera scegliamo insieme cosa guardare. "
        "Vieni anche tu: $_link";
    launchUrl(Uri.parse("https://wa.me/?text=${Uri.encodeComponent(text)}"), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            followsSomeone ? "Ancora niente dai tuoi amici" : "Il cinema è più bello in compagnia",
            style: AppText.display(22),
          ),
          const SizedBox(height: 8),
          Text(
            followsSomeone
                ? "Le persone che segui non hanno ancora registrato nessuna visione. Porta qui chi guarda film con te."
                : "Qui vedrai cosa guardano i tuoi amici, con voti e recensioni. Invitali a unirsi a TwoSeats.",
            style: const TextStyle(color: AppColors.textMuted, fontSize: 15, height: 1.45),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _whatsApp,
            icon: const Icon(Icons.send_rounded, size: 18),
            label: const Text("Invita su WhatsApp", maxLines: 1),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: _link));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("Link copiato: incollalo a chi vuoi invitare.")),
              );
            },
            icon: const Icon(Icons.link_rounded, size: 18),
            label: const Text("Copia il link", maxLines: 1),
          ),
          const SizedBox(height: 4),
          Center(
            child: TextButton(
              onPressed: () => MainScreen.openTab(context, MainScreen.searchTab),
              child: const Text("Cerca chi conosci già"),
            ),
          ),
        ],
      ),
    );
  }
}
