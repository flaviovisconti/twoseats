import 'package:flutter/material.dart';
import 'main_screen.dart';
import 'package:provider/provider.dart';
import '../models/user_profile.dart';
import '../providers/auth_provider.dart';
import '../services/social_service.dart';
import '../services/user_service.dart';
import '../services/watchlist_service.dart';
import '../theme/app_theme.dart';
import 'package:image_picker/image_picker.dart';
import '../widgets/feed_post_card.dart';
import '../widgets/friends_feed.dart';
import '../widgets/ui/pressable.dart';
import '../widgets/ui/common.dart';
import '../widgets/ui/monthly_bars.dart';
import '../widgets/ui/poster_tile.dart';
import '../widgets/ui/poster_tint.dart';
import '../widgets/ui/skeleton.dart';
import '../widgets/ui/star_rating.dart';
import '../widgets/moderation.dart';
import 'settings_screen.dart';
import 'year_recap_screen.dart';

// Profilo di un utente: intestazione, statistiche e diario dei film visti.
// Usato sia per il proprio profilo (tab "Profilo") sia aprendo un utente dal feed.
class UserProfileScreen extends StatefulWidget {
  final String userId;

  // Username già noto (dal feed): lo mostro subito mentre il profilo si carica
  final String? initialUsername;

  const UserProfileScreen({
    super.key,
    required this.userId,
    this.initialUsername,
  });

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  final SocialService _socialService = SocialService();
  final UserService _userService = UserService();
  late Future<UserProfile> _profileFuture;

  // Solo nel proprio profilo: "Il mio diario" oppure il feed "Amici"
  bool _showFriends = false;
  final GlobalKey<FriendsFeedState> _feedKey = GlobalKey<FriendsFeedState>();
  bool _uploadingAvatar = false;

  String? get _viewerId => context.read<AuthProvider>().user?["id"]?.toString();

  bool get _isOwnProfile => widget.userId == _viewerId;

  @override
  void initState() {
    super.initState();
    _profileFuture = _socialService.getUserProfile(widget.userId);
    WatchlistService.changes.addListener(_refresh);
  }

  @override
  void dispose() {
    WatchlistService.changes.removeListener(_refresh);
    super.dispose();
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    if (_showFriends) _feedKey.currentState?.reload();
    final future = _socialService.getUserProfile(widget.userId);
    setState(() {
      _profileFuture = future;
    });
    try {
      await future;
    } catch (_) {
      // L'errore viene già mostrato dal FutureBuilder
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isOwnProfile ? "Profilo" : (widget.initialUsername ?? "Profilo")),
        actions: [
          if (_isOwnProfile)
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              tooltip: "Impostazioni",
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                );
                // Sblocchi e preferenze possono cambiare il profilo
                _refresh();
              },
            )
          else
            PopupMenuButton<String>(
              tooltip: "Altre azioni",
              onSelected: _onOtherAction,
              itemBuilder: (_) => [
                const PopupMenuItem(value: "report", child: Text("Segnala utente")),
                PopupMenuItem(
                  value: _blocked ? "unblock" : "block",
                  child: Text(_blocked ? "Sblocca" : "Blocca"),
                ),
              ],
            ),
        ],
      ),
      body: FutureBuilder<UserProfile>(
        future: _profileFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return _buildLoading();
          }

          if (snapshot.hasError) {
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 80),
                  MessageState(
                    icon: Icons.cloud_off_rounded,
                    title: "Profilo non disponibile",
                    message: friendlyError(snapshot.error!),
                    actionLabel: "Riprova",
                    onAction: _refresh,
                    isError: true,
                  ),
                ],
              ),
            );
          }

          final profile = snapshot.data!;
          _blocked = profile.blockedByMe;
          if (_isOwnProfile) UserService.myAvatarVersion.value = profile.avatarVersion;
          final latestPoster =
              profile.posts.isNotEmpty ? profile.posts.first.posterPath : null;

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              children: [
                PosterTintBuilder(
                  posterPath: latestPoster,
                  builder: (context, tint) => _buildHeader(profile, tint),
                ),
                if (_isOwnProfile)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                    child: SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: false, label: Text("Il mio diario")),
                          ButtonSegment(value: true, label: Text("Amici")),
                        ],
                        selected: {_showFriends},
                        showSelectedIcon: false,
                        onSelectionChanged: (value) => setState(() => _showFriends = value.first),
                      ),
                    ),
                  ),
                if (_showFriends) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 4),
                    child: Text("Dai tuoi amici", style: AppText.display(22)),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 0, 20, 14),
                    child: Text(
                      "Le ultime visioni delle persone che segui",
                      style: TextStyle(color: AppColors.textMuted),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: FriendsFeed(key: _feedKey),
                  ),
                ] else ...[
                _buildWatchlist(profile),
                if (profile.logCount > 0) _buildRecapEntry(profile),
                if (profile.stats != null && profile.logCount > 0)
                  _buildStats(profile.stats!),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 28, 20, 14),
                  child: Text("Diario", style: AppText.display(22)),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: profile.posts.isEmpty
                      ? _buildEmptyDiary()
                      : Column(
                          children: [
                            // Dentro il profilo non serve riaprire l'autore toccando il nome
                            for (final post in profile.posts)
                              FeedPostCard(
                                key: ValueKey(post.logId),
                                post: post,
                                openAuthorOnTap: false,
                                onChanged: _refresh,
                              ),
                          ],
                        ),
                ),
                ],
                const SizedBox(height: 16),
              ],
            ),
          );
        },
      ),
    );
  }

  // Il proprio avatar: toccandolo si sceglie o si toglie la foto profilo
  Widget _buildOwnAvatar(UserProfile profile) {
    return Pressable(
      onTap: _uploadingAvatar ? null : () => _changeAvatar(profile),
      semanticLabel: profile.avatarVersion == null ? "Aggiungi una foto profilo" : "Cambia la foto profilo",
      focusRadius: 40,
      child: SizedBox(
        width: 76,
        height: 76,
        child: Stack(
          children: [
            UserAvatar(
              username: profile.username,
              size: 72,
              highlighted: true,
              userId: profile.userId,
              avatarVersion: profile.avatarVersion,
            ),
            if (_uploadingAvatar)
              const Positioned.fill(
                right: 4,
                bottom: 4,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: Color(0x99141210), shape: BoxShape.circle),
                  child: Center(
                    child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4)),
                  ),
                ),
              ),
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.background, width: 2),
                ),
                child: const Icon(Icons.photo_camera_rounded, size: 15, color: AppColors.onAccent),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _changeAvatar(UserProfile profile) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text("Foto profilo", style: AppText.display(20)),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text("Scegli una foto"),
              subtitle: const Text("La ritagliamo in un quadrato", style: TextStyle(color: AppColors.textFaint)),
              onTap: () => Navigator.pop(context, "pick"),
            ),
            if (profile.avatarVersion != null)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
                title: const Text("Togli la foto", style: TextStyle(color: AppColors.error)),
                onTap: () => Navigator.pop(context, "remove"),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (choice == "remove") {
        setState(() => _uploadingAvatar = true);
        await UserService().removeAvatar();
        messenger.showSnackBar(const SnackBar(content: Text("Foto tolta.")));
      } else {
        // L'app la riduce già prima di inviarla: meno attesa e meno dati
        final file = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: 1024,
          maxHeight: 1024,
          imageQuality: 88,
        );
        if (file == null || !mounted) return;
        setState(() => _uploadingAvatar = true);
        await UserService().uploadAvatar(await file.readAsBytes(), file.name);
        messenger.showSnackBar(const SnackBar(content: Text("Foto profilo aggiornata.")));
      }
      await _refresh();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Widget _buildLoading() {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      children: const [
        Row(
          children: [
            Skeleton(width: 72, height: 72, radius: 36),
            SizedBox(width: 16),
            Skeleton(width: 140, height: 24),
          ],
        ),
        SizedBox(height: 28),
        Skeleton(height: 44),
        SizedBox(height: 32),
        FeedPostSkeleton(),
      ],
    );
  }

  // Intestazione illuminata dalla locandina dell'ultimo film registrato
  Widget _buildHeader(UserProfile profile, Color? tint) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            (tint ?? AppColors.background).withOpacity(tint == null ? 1 : 0.28),
            AppColors.background,
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _isOwnProfile ? _buildOwnAvatar(profile) : UserAvatar(
                username: profile.username,
                size: 72,
                userId: profile.userId,
                avatarVersion: profile.avatarVersion,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.username,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.display(30),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "${profile.followers} follower · ${profile.following} seguiti",
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontFeatures: AppText.tabular,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!_isOwnProfile && profile.blockedByMe) _buildBlockedNotice(profile),
          if (!_isOwnProfile && !profile.blockedByMe) ...[
            const SizedBox(height: 16),
            _buildCompatibility(profile),
            _buildFollowButton(profile),
          ],
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(child: _Stat(value: "${profile.filmCount}", label: "Film")),
              Expanded(
                  child: _Stat(value: "${profile.reviewCount}", label: "Recensioni")),
              Expanded(
                child: _Stat(
                  value: profile.averageRating != null
                      ? formatRating(profile.averageRating!)
                      : "-",
                  label: "Voto medio",
                  icon: Icons.star_rounded,
                ),
              ),
              Expanded(
                child: _Stat(
                  value: "${profile.likesReceived}",
                  label: "Mi piace",
                  icon: Icons.favorite_rounded,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------- Segnala e blocca ----------

  // Aggiornato dal profilo caricato
  bool _blocked = false;

  String get _username => widget.initialUsername ?? "questo utente";

  Future<void> _onOtherAction(String action) async {
    switch (action) {
      case "report":
        showReportSheet(context, type: "USER", targetId: widget.userId);
      case "block":
        if (await confirmBlock(context, userId: widget.userId, username: _username)) _refresh();
      case "unblock":
        await _unblock();
    }
  }

  Future<void> _unblock() async {
    try {
      await _userService.unblock(widget.userId);
      _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  Widget _buildBlockedNotice(UserProfile profile) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(
          children: [
            const Icon(Icons.block_rounded, color: AppColors.textMuted),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                "Hai bloccato ${profile.username}: non vedi i suoi contenuti e lui non vede i tuoi.",
                style: const TextStyle(color: AppColors.textMuted, height: 1.4),
              ),
            ),
            TextButton(onPressed: _unblock, child: const Text("Sblocca")),
          ],
        ),
      ),
    );
  }

  // ---------- Segui ----------

  // null = vale quello che dice il server; altrimenti la scelta appena fatta
  bool? _followOverride;
  bool _followBusy = false;

  Widget _buildFollowButton(UserProfile profile) {
    final following = _followOverride ?? profile.followedByMe;
    return SizedBox(
      width: double.infinity,
      height: 44,
      child: following
          ? OutlinedButton.icon(
              onPressed: _followBusy ? null : () => _toggleFollow(true),
              icon: const Icon(Icons.check_rounded, size: 18),
              label: const Text("Segui già"),
            )
          : FilledButton.icon(
              onPressed: _followBusy ? null : () => _toggleFollow(false),
              icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
              label: const Text("Segui"),
            ),
    );
  }

  Future<void> _toggleFollow(bool currentlyFollowing) async {
    setState(() {
      _followOverride = !currentlyFollowing;
      _followBusy = true;
    });
    try {
      if (currentlyFollowing) {
        await _userService.unfollow(widget.userId);
      } else {
        await _userService.follow(widget.userId);
      }
      await _refresh();
      if (mounted) setState(() => _followOverride = null);
    } catch (e) {
      if (!mounted) return;
      setState(() => _followOverride = currentlyFollowing);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    } finally {
      if (mounted) setState(() => _followBusy = false);
    }
  }

  // ---------- Compatibilità ----------

  // "Gusti compatibili al 78%" sul profilo di un'altra persona
  Widget _buildCompatibility(UserProfile profile) {
    final percent = profile.compatibility;
    final String text;
    if (percent != null) {
      text = "Avete votato ${profile.commonTitles} titoli in comune.";
    } else if (profile.commonTitles > 0) {
      text = "Avete ${profile.commonTitles == 1 ? "un titolo votato" : "${profile.commonTitles} titoli votati"} "
          "in comune: ne servono almeno 3 per la compatibilità.";
    } else {
      text = "Non avete ancora votato gli stessi titoli.";
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          if (percent != null) ...[
            SizedBox(
              width: 52,
              height: 52,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CircularProgressIndicator(
                    value: percent / 100,
                    strokeWidth: 4,
                    backgroundColor: AppColors.surfaceHighest,
                  ),
                  Center(
                    child: Text(
                      "$percent%",
                      style: AppText.display(14).copyWith(fontFeatures: AppText.tabular),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  percent == null ? "Compatibilità" : "Gusti compatibili al $percent%",
                  style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(text, style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------- Riepilogo dell'anno ----------

  Widget _buildRecapEntry(UserProfile profile) {
    final year = DateTime.now().year;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
      child: OutlinedButton.icon(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => YearRecapScreen(userId: widget.userId, year: year),
          ),
        ),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(double.infinity, 52),
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 16),
        ),
        icon: const Icon(Icons.auto_awesome_outlined),
        label: Text(_isOwnProfile ? "Il tuo $year al cinema" : "Il suo $year al cinema"),
      ),
    );
  }

  // ---------- Statistiche ----------

  Widget _buildStats(ProfileStats stats) {
    final hours = stats.totalMinutes ~/ 60;
    final minutes = stats.totalMinutes % 60;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("In numeri", style: AppText.display(22)),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _BigFigure(
                  value: stats.totalMinutes == 0
                      ? "-"
                      : minutes == 0
                          ? "$hours h"
                          : "$hours h $minutes min",
                  label: "di film guardati",
                ),
              ),
              if (stats.topDirector != null)
                Expanded(
                  child: _BigFigure(
                    value: stats.topDirector!.name,
                    label: "il regista che guardi di più (${stats.topDirector!.count} film)",
                    small: true,
                  ),
                ),
            ],
          ),
          if (stats.topGenres.isNotEmpty) ...[
            const SizedBox(height: 20),
            const Text(
              "Generi preferiti",
              style: TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final g in stats.topGenres)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: const ShapeDecoration(
                      color: AppColors.surfaceHigh,
                      shape: StadiumBorder(side: BorderSide(color: AppColors.line)),
                    ),
                    child: Text(
                      "${g.name} · ${g.count}",
                      style: const TextStyle(
                        color: AppColors.textBody,
                        fontWeight: FontWeight.w600,
                        fontFeatures: AppText.tabular,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (stats.lastMonths.isNotEmpty) ...[
            const SizedBox(height: 24),
            const Text(
              "Visioni negli ultimi 6 mesi",
              style: TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            MonthlyBars(months: stats.lastMonths),
          ],
        ],
      ),
    );
  }

  // Riga orizzontale dei titoli da vedere, come le sezioni della Home
  Widget _buildWatchlist(UserProfile profile) {
    final items = profile.watchlist;
    // Sul profilo di un altro, una lista vuota non dice niente: la nascondo
    if (items.isEmpty && !_isOwnProfile) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text("Da vedere", style: AppText.display(22)),
              const SizedBox(width: 8),
              if (items.isNotEmpty)
                Text(
                  "${items.length}",
                  style: const TextStyle(
                    color: AppColors.textFaint,
                    fontWeight: FontWeight.w600,
                    fontFeatures: AppText.tabular,
                  ),
                ),
            ],
          ),
        ),
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Icon(Icons.bookmark_add_outlined, color: AppColors.textFaint),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    "Salva quello che vuoi guardare con il pulsante \"Da vedere\" nella scheda del titolo.",
                    style: TextStyle(color: AppColors.textMuted, height: 1.45),
                  ),
                ),
              ],
            ),
          )
        else
          SizedBox(
            height: 112 * 1.5 + 52,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, index) => PosterTile(
                movie: items[index],
                width: 112,
                height: 168,
                showType: true,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyDiary() {
    return MessageState(
      icon: Icons.movie_outlined,
      title: _isOwnProfile ? "Il tuo diario è vuoto" : "Diario vuoto",
      message: _isOwnProfile
          ? "Qui finiscono i film e le serie che guardi, con il tuo voto."
          : "Non ha ancora registrato nessun film.",
      actionLabel: _isOwnProfile ? "Cerca il primo film" : null,
      onAction: _isOwnProfile ? () => MainScreen.openTab(context, MainScreen.searchTab) : null,
    );
  }
}

class _BigFigure extends StatelessWidget {
  final String value;
  final String label;
  final bool small;

  const _BigFigure({required this.value, required this.label, this.small = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppText.display(small ? 20 : 28).copyWith(fontFeatures: AppText.tabular),
          ),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(color: AppColors.textFaint, fontSize: 12)),
        ],
      ),
    );
  }
}

// Numero grande con etichetta sotto, senza riquadro
class _Stat extends StatelessWidget {
  final String value;
  final String label;
  final IconData? icon;

  const _Stat({required this.value, required this.label, this.icon});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: AppColors.accent),
              const SizedBox(width: 3),
            ],
            Flexible(
              child: Text(
                value,
                overflow: TextOverflow.ellipsis,
                style: AppText.display(24).copyWith(
                  fontFeatures: AppText.tabular,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(color: AppColors.textFaint, fontSize: 12),
        ),
      ],
    );
  }
}
