import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/feed_post.dart';
import '../providers/auth_provider.dart';
import '../screens/movie_details_screen.dart';
import '../screens/user_profile_screen.dart';
import '../services/movie_service.dart';
import '../services/social_service.dart';
import '../theme/app_theme.dart';
import '../utils/time_ago.dart';
import 'comments_bottom_sheet.dart';
import 'moderation.dart';
import 'review_bottom_sheet.dart';
import 'share/review_share_card.dart';
import 'share/share_preview_screen.dart';
import 'ui/common.dart';
import 'ui/poster_image.dart';
import 'ui/poster_tint.dart';
import 'ui/pressable.dart';
import 'ui/star_rating.dart';

class FeedPostCard extends StatefulWidget {
  final FeedPost post;

  // Se true, toccando nome o avatar si apre il profilo dell'autore
  final bool openAuthorOnTap;
  // "Lo segui" accanto al nome: inutile nel feed Amici, dove li segui tutti
  final bool showFollowBadge;

  // Nella scheda del film il film è già in pagina: si mostra solo il voto
  final bool showMovie;

  // Chiamato dopo aver modificato o eliminato la propria visione: chi mostra la card ricarica
  final VoidCallback? onChanged;

  const FeedPostCard({
    super.key,
    required this.post,
    this.openAuthorOnTap = true,
    this.showFollowBadge = true,
    this.showMovie = true,
    this.onChanged,
  });

  @override
  State<FeedPostCard> createState() => _FeedPostCardState();
}

class _FeedPostCardState extends State<FeedPostCard> {
  final SocialService _socialService = SocialService();
  final MovieService _movieService = MovieService();

  // Copia locale dei contatori: si aggiornano subito al tocco
  late bool _liked;
  late int _likeCount;
  late int _commentCount;
  bool _likeInProgress = false;
  bool _spoilerVisible = false;

  @override
  void initState() {
    super.initState();
    _syncFromPost();
  }

  // Quando il feed viene ricaricato la card riceve un post aggiornato
  @override
  void didUpdateWidget(FeedPostCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.post != widget.post) {
      _syncFromPost();
    }
  }

  void _syncFromPost() {
    _liked = widget.post.likedByMe;
    _likeCount = widget.post.likeCount;
    _commentCount = widget.post.commentCount;
  }

  Future<void> _toggleLike() async {
    final userId = context.read<AuthProvider>().user?["id"]?.toString();
    if (userId == null || _likeInProgress) return;

    final wasLiked = _liked;

    // Aggiornamento "ottimistico": cambio subito l'interfaccia, poi chiedo al server
    setState(() {
      _likeInProgress = true;
      _liked = !wasLiked;
      _likeCount += wasLiked ? -1 : 1;
    });

    try {
      final status = wasLiked
          ? await _socialService.unlikePost(widget.post.logId)
          : await _socialService.likePost(widget.post.logId);
      if (!mounted) return;
      setState(() {
        _liked = status.likedByMe;
        _likeCount = status.likeCount;
      });
    } catch (e) {
      if (!mounted) return;
      // Il server ha dato errore: torno allo stato precedente
      setState(() {
        _liked = wasLiked;
        _likeCount += wasLiked ? 1 : -1;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Mi piace non salvato. Riprova.")),
      );
    } finally {
      if (mounted) setState(() => _likeInProgress = false);
    }
  }

  void _openComments() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => CommentsBottomSheet(
        logId: widget.post.logId,
        onCountChanged: (count) {
          if (mounted) setState(() => _commentCount = count);
        },
      ),
    );
  }

  Future<void> _openMovie() async {
    try {
      final movie = await _movieService.getMedia(
          widget.post.mediaType, widget.post.tmdbId);
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => MovieDetailsScreen(movie: movie)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Impossibile aprire la scheda del film.")),
      );
    }
  }

  bool get _isMine {
    final myId = context.read<AuthProvider>().user?["id"]?.toString();
    return myId != null && myId == widget.post.userId;
  }

  // Voto, recensione e spoiler della propria visione
  Future<void> _editLog() async {
    final post = widget.post;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ReviewBottomSheet(
        tmdbId: post.tmdbId,
        mediaType: post.mediaType,
        movieTitle: post.movieTitle ?? "",
        logId: post.logId,
        initialRating: post.rating,
        initialText: post.reviewText,
        initialSpoilers: post.hasSpoilers == true,
        initialRewatch: post.isRewatch,
      ),
    );
    if (saved == true) widget.onChanged?.call();
  }

  Future<void> _deleteLog() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Togliere dal diario?"),
        content: const Text("Spariscono anche recensione, Mi piace e commenti."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Annulla")),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Togli", style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _socialService.deleteLog(widget.post.logId);
      widget.onChanged?.call();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  void _shareAsImage() {
    final post = widget.post;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SharePreviewScreen(
          card: ReviewShareCard(post: post),
          fileName: "twoseats-${post.tmdbId}.png",
          imageUrls: [
            if (post.posterPath != null) "https://image.tmdb.org/t/p/w342${post.posterPath}",
          ],
          shareText: "${post.movieTitle ?? ""} su TwoSeats",
        ),
      ),
    );
  }

  void _openAuthor() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => UserProfileScreen(
          userId: widget.post.userId,
          initialUsername: widget.post.username,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;

    return PosterTintBuilder(
      posterPath: post.posterPath,
      builder: (context, tint) {
        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(
            color: tint == null ? AppColors.surface : null,
            borderRadius: BorderRadius.circular(AppRadius.card),
            // La luce della locandina che si riflette sulla card
            gradient: tint == null
                ? null
                : LinearGradient(
                    begin: Alignment.topLeft,
                    end: const Alignment(0.6, 0.9),
                    colors: [
                      Color.alphaBlend(
                          tint.withOpacity(0.22), AppColors.surface),
                      AppColors.surface,
                    ],
                  ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(post),
                const SizedBox(height: 14),
                if (widget.showMovie)
                  _buildMovieRow(post, tint)
                else
                  _buildRatingOnly(post),
                if (post.reviewText != null && post.reviewText!.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _buildReview(post),
                  ),
                ],
                const SizedBox(height: 4),
                _buildActions(),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(FeedPost post) {
    final header = Row(
      children: [
        UserAvatar(username: post.username, size: 36, userId: post.userId, avatarVersion: post.avatarVersion),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      post.username,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  if (post.byFollowed && widget.showFollowBadge) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: ShapeDecoration(
                        color: AppColors.accent.withOpacity(0.16),
                        shape: const StadiumBorder(),
                      ),
                      child: const Text(
                        "Lo segui",
                        style: TextStyle(
                          color: AppColors.accent,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(
                // I post vecchi non hanno createdAt: mostro la data di visione
                post.createdAt != null
                    ? timeAgo(post.createdAt)
                    : post.watchDate,
                style: const TextStyle(color: AppColors.textFaint, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );

    final tappable = widget.openAuthorOnTap ? Pressable(onTap: _openAuthor, child: header) : header;
    if (!_isMine) {
      // Recensioni degli altri: segnala o blocca l'autore
      return Row(
        children: [
          Expanded(child: tappable),
          PopupMenuButton<String>(
            tooltip: "Altre azioni",
            icon: const Icon(Icons.more_horiz_rounded, color: AppColors.textMuted),
            onSelected: (value) async {
              if (value == "report") {
                showReportSheet(context, type: "LOG", targetId: widget.post.logId);
              } else if (await confirmBlock(context,
                  userId: widget.post.userId, username: widget.post.username)) {
                widget.onChanged?.call();
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: "report", child: Text("Segnala recensione")),
              PopupMenuItem(value: "block", child: Text("Blocca ${widget.post.username}")),
            ],
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: tappable),
        PopupMenuButton<String>(
          tooltip: "Altre azioni",
          icon: const Icon(Icons.more_horiz_rounded, color: AppColors.textMuted),
          onSelected: (value) {
            switch (value) {
              case "edit":
                _editLog();
              case "share":
                _shareAsImage();
              case "delete":
                _deleteLog();
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: "edit",
              child: Text(widget.post.isUnrated ? "Dai un voto" : "Modifica voto e recensione"),
            ),
            if (!widget.post.isUnrated)
              const PopupMenuItem(value: "share", child: Text("Condividi come immagine")),
            const PopupMenuItem(value: "delete", child: Text("Togli dal diario")),
          ],
        ),
      ],
    );
  }

  // Voto, oppure (visione scelta nel Match e non votata) un invito a votarla
  Widget _buildStars(FeedPost post) {
    if (!post.isUnrated) return StarRating(rating: post.rating, size: 16);
    if (!_isMine) {
      return const Text("Non ancora votato", style: TextStyle(color: AppColors.textFaint, fontSize: 13));
    }
    return TextButton.icon(
      onPressed: _editLog,
      style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 32)),
      icon: const Icon(Icons.star_outline_rounded, size: 18),
      label: const Text("Dai un voto"),
    );
  }

  // "Scelto nel Match con anna e bruno"
  Widget _buildWatchedWith(FeedPost post) {
    if (post.watchedWith.isEmpty) return const SizedBox.shrink();
    final names = post.watchedWith;
    final people = names.length == 1
        ? names.first
        : "${names.sublist(0, names.length - 1).join(", ")} e ${names.last}";
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          const Icon(Icons.groups_2_outlined, size: 14, color: AppColors.textFaint),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              "Scelto nel Match con $people",
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.textFaint, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMovieRow(FeedPost post, Color? tint) {
    return Pressable(
      onTap: _openMovie,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedContainer(
            duration: AppMotion.of(context, AppMotion.tint),
            curve: AppMotion.easeOut,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.poster),
              boxShadow: [
                BoxShadow(
                  color: (tint ?? Colors.black).withOpacity(0.35),
                  offset: const Offset(0, 8),
                  blurRadius: 20,
                ),
              ],
            ),
            child: PosterImage(
              posterPath: post.posterPath,
              title: post.movieTitle,
              width: 76,
              height: 114,
              size: "w185",
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  post.movieTitle ?? "Film #${post.tmdbId}",
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.display(20),
                ),
                const SizedBox(height: 8),
                _buildStars(post),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      post.isRewatch
                          ? Icons.replay_rounded
                          : Icons.visibility_outlined,
                      size: 14,
                      color: AppColors.textFaint,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        "${post.isRewatch ? "Rivisto" : "Visto"} il ${_formatDate(post.watchDate)}",
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textFaint,
                          fontSize: 12,
                          fontFeatures: AppText.tabular,
                        ),
                      ),
                    ),
                  ],
                ),
                _buildWatchedWith(post),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRatingOnly(FeedPost post) {
    return Row(
      children: [
        _buildStars(post),
        const SizedBox(width: 10),
        if (post.isRewatch)
          const Row(
            children: [
              Icon(Icons.replay_rounded, size: 14, color: AppColors.textFaint),
              SizedBox(width: 4),
              Text(
                "Rivisto",
                style: TextStyle(color: AppColors.textFaint, fontSize: 12),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildReview(FeedPost post) {
    final text = Text(
      post.reviewText!,
      style: const TextStyle(
        color: AppColors.textBody,
        fontSize: 15,
        height: 1.5,
      ),
    );

    // Lo spoiler si nasconde solo agli altri: la propria recensione si legge sempre
    final myId = context.read<AuthProvider>().user?["id"]?.toString();
    final isMine = myId != null && myId == post.userId;
    if (post.hasSpoilers != true || isMine) return text;

    // Spoiler: il testo resta sfocato finché non lo si tocca
    final blur = _spoilerVisible ? 0.0 : 7.0;
    return Pressable(
      onTap: _spoilerVisible ? null : () => setState(() => _spoilerVisible = true),
      child: Stack(
        alignment: Alignment.center,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(end: blur),
            duration: AppMotion.of(context, AppMotion.fast),
            curve: AppMotion.easeOut,
            builder: (context, sigma, child) => ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
              child: child,
            ),
            child: ExcludeSemantics(excluding: !_spoilerVisible, child: text),
          ),
          AnimatedOpacity(
            opacity: _spoilerVisible ? 0 : 1,
            duration: AppMotion.of(context, AppMotion.fast),
            child: IgnorePointer(
              ignoring: _spoilerVisible,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: const ShapeDecoration(
                  color: AppColors.surfaceHighest,
                  shape: StadiumBorder(),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.visibility_off_outlined,
                        size: 16, color: AppColors.accent),
                    SizedBox(width: 8),
                    Text(
                      "Spoiler: tocca per leggere",
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActions() {
    return Row(
      children: [
        IconButton(
          onPressed: _toggleLike,
          tooltip: _liked ? "Togli Mi piace" : "Mi piace",
          icon: AnimatedSwitcher(
            duration: AppMotion.of(context, AppMotion.press),
            transitionBuilder: (child, animation) => ScaleTransition(
              scale: Tween<double>(begin: 0.8, end: 1).animate(animation),
              child: FadeTransition(opacity: animation, child: child),
            ),
            child: Icon(
              _liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              key: ValueKey(_liked),
              color: _liked ? AppColors.accent : AppColors.textMuted,
              size: 22,
            ),
          ),
        ),
        _Count(_likeCount),
        const SizedBox(width: 8),
        IconButton(
          onPressed: _openComments,
          tooltip: "Commenti",
          icon: const Icon(Icons.chat_bubble_outline_rounded,
              color: AppColors.textMuted, size: 21),
        ),
        _Count(_commentCount),
      ],
    );
  }
}

class _Count extends StatelessWidget {
  final int value;

  const _Count(this.value);

  @override
  Widget build(BuildContext context) {
    return Text(
      "$value",
      style: const TextStyle(
        color: AppColors.textMuted,
        fontSize: 13,
        fontWeight: FontWeight.w600,
        fontFeatures: AppText.tabular,
      ),
    );
  }
}

// "2026-10-01" -> "1 ott 2026"
String _formatDate(String isoDate) {
  final date = DateTime.tryParse(isoDate);
  if (date == null) return isoDate;
  const months = [
    "gen", "feb", "mar", "apr", "mag", "giu",
    "lug", "ago", "set", "ott", "nov", "dic",
  ];
  return "${date.day} ${months[date.month - 1]} ${date.year}";
}
