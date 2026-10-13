import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../models/home_section.dart';
import '../services/movie_service.dart';
import '../services/notification_service.dart';
import '../services/series_service.dart';
import '../services/watchlist_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/common.dart';
import '../widgets/ui/poster_tile.dart';
import '../widgets/ui/skeleton.dart';
import '../widgets/ui/pressable.dart';
import 'notifications_screen.dart';
import 'tonight_screen.dart';

// Home di scoperta: righe di locandine da scorrere, filtrabili per film e serie TV
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final MovieService _movieService = MovieService();

  // Stesse scelte (e stesso ordine) di Stasera e Sorprendimi
  String _filter = "all";

  // Una richiesta per filtro: tornando a un filtro già visto non si ricarica
  final Map<String, Future<List<HomeSection>>> _cache = {};

  @override
  void initState() {
    super.initState();
    WatchlistService.changes.addListener(_onWatchlistChanged);
    SeriesService.changes.addListener(_onWatchlistChanged);
  }

  @override
  void dispose() {
    WatchlistService.changes.removeListener(_onWatchlistChanged);
    SeriesService.changes.removeListener(_onWatchlistChanged);
    super.dispose();
  }

  // Lista "Da vedere" e avanzamento delle serie cambiano consigli e "Continua a guardare":
  // le sezioni salvate non valgono più
  void _onWatchlistChanged() {
    if (!mounted) return;
    setState(_cache.clear);
  }

  Future<List<HomeSection>> _load(String filter, {bool force = false}) {
    if (force) _cache.remove(filter);
    return _cache.putIfAbsent(filter, () {
      return _movieService.getHome(filter);
    });
  }

  Future<void> _refresh() async {
    final future = _load(_filter, force: true);
    setState(() {});
    try {
      await future;
    } catch (_) {
      // L'errore viene già mostrato dal FutureBuilder
    }
  }

  @override
  Widget build(BuildContext context) {
    final filter = _filter;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SvgPicture.asset("assets/images/twoseats_mark.svg", height: 30, excludeFromSemantics: true),
            const SizedBox(width: 8),
            const Text("TwoSeats"),
          ],
        ),
        actions: [
          // Campanella con il numero di notifiche non lette
          ValueListenableBuilder<int>(
            valueListenable: NotificationService.unread,
            builder: (context, unread, _) => IconButton(
              tooltip: unread == 0 ? "Notifiche" : "Notifiche, $unread non lette",
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const NotificationsScreen()),
              ),
              icon: Badge(
                isLabelVisible: unread > 0,
                backgroundColor: AppColors.accent,
                textColor: AppColors.onAccent,
                label: Text(unread > 99 ? "99+" : "$unread"),
                child: const Icon(Icons.notifications_none_rounded),
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: "movie", label: Text("Film")),
                  ButtonSegment(value: "tv", label: Text("Serie TV")),
                  ButtonSegment(value: "all", label: Text("Entrambi")),
                ],
                selected: {_filter},
                showSelectedIcon: false,
                onSelectionChanged: (value) => setState(() => _filter = value.first),
              ),
            ),
          ),
        ),
      ),
      body: FutureBuilder<List<HomeSection>>(
        key: ValueKey(filter),
        future: _load(filter),
        builder: (context, snapshot) {
          // Durante il trascina-per-aggiornare restano visibili le sezioni di prima
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const _HomeSkeleton();
          }

          if (snapshot.hasError) {
            return _scrollable(
              MessageState(
                icon: Icons.cloud_off_rounded,
                title: "Home non disponibile",
                message: friendlyError(snapshot.error!),
                actionLabel: "Riprova",
                onAction: _refresh,
                isError: true,
              ),
            );
          }

          final sections = snapshot.data ?? [];
          if (sections.isEmpty) {
            return _scrollable(
              const MessageState(
                icon: Icons.movie_filter_outlined,
                title: "Niente da mostrare",
                message: "Non riusciamo a caricare i titoli. Controlla la connessione e riprova.",
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 24),
              itemCount: sections.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) return const _TonightEntry();
                final section = sections[index - 1];
                return _SectionRow(
                  section: section,
                  // I consigli personali hanno le locandine più grandi
                  featured: section.key == "for_you",
                  showType: filter == "all",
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

// Ingresso a "Cosa guardo stasera?" in cima alla Home
class _TonightEntry extends StatelessWidget {
  const _TonightEntry();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Pressable(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const TonightScreen()),
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.card),
            gradient: LinearGradient(
              colors: [AppColors.accent.withOpacity(0.22), AppColors.surface],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(color: AppColors.accent.withOpacity(0.4)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Cosa guardo stasera?", style: AppText.display(20)),
                    const SizedBox(height: 4),
                    const Text(
                      "Scegli umore e tempo: ti mostriamo cosa c'è sui tuoi abbonamenti",
                      style: TextStyle(color: AppColors.textMuted, fontSize: 13, height: 1.4),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.arrow_forward_rounded, color: AppColors.accent),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionRow extends StatelessWidget {
  final HomeSection section;
  final bool featured;
  final bool showType;

  const _SectionRow({
    required this.section,
    required this.featured,
    required this.showType,
  });

  @override
  Widget build(BuildContext context) {
    final posterWidth = featured ? 148.0 : 112.0;
    final posterHeight = posterWidth * 1.5;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(section.title, style: AppText.display(featured ? 24 : 20)),
              if (section.subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  section.subtitle!,
                  style: const TextStyle(color: AppColors.textFaint, fontSize: 13),
                ),
              ],
            ],
          ),
        ),
        SizedBox(
          height: posterHeight + 52,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: section.items.length,
            separatorBuilder: (_, __) => SizedBox(width: section.ranked ? 4 : 12),
            itemBuilder: (context, index) {
              final movie = section.items[index];
              final tile = PosterTile(
                movie: movie,
                width: posterWidth,
                height: posterHeight,
                showType: showType,
              );
              if (!section.ranked) return tile;
              return _RankedTile(rank: index + 1, child: tile);
            },
          ),
        ),
      ],
    );
  }
}

// Locandina della classifica con il numero grande delineato accanto
class _RankedTile extends StatelessWidget {
  final int rank;
  final Widget child;

  const _RankedTile({required this.rank, required this.child});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: rank == 10 ? 92 : 56,
          height: 168,
          child: Align(
            alignment: Alignment.bottomRight,
            child: Text(
              "$rank",
              semanticsLabel: "Posizione $rank",
              style: AppText.display(112, weight: FontWeight.w800).copyWith(
                height: 0.9,
                letterSpacing: -6,
                foreground: Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 2
                  ..color = AppColors.accent,
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        child,
      ],
    );
  }
}

class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: 24),
      children: [
        for (final width in [148.0, 112.0, 112.0])
          Padding(
            padding: const EdgeInsets.only(bottom: 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 14),
                  child: Skeleton(width: 180, height: 20),
                ),
                SizedBox(
                  height: width * 1.5,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: 5,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (_, __) => Skeleton(
                      width: width,
                      height: width * 1.5,
                      radius: AppRadius.poster,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
