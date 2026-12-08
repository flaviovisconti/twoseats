import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/feed_post.dart';
import '../models/movie.dart';
import '../models/watch_providers.dart';
import 'package:url_launcher/url_launcher.dart';
import '../providers/auth_provider.dart';
import '../services/movie_service.dart';
import '../services/social_service.dart';
import '../services/user_service.dart';
import '../widgets/series_progress_card.dart';
import '../services/watchlist_service.dart';
import '../theme/app_theme.dart';
import '../widgets/feed_post_card.dart';
import '../widgets/review_bottom_sheet.dart';
import '../widgets/ui/common.dart';
import '../widgets/ui/poster_image.dart';
import '../widgets/ui/poster_tint.dart';
import '../widgets/ui/provider_logos.dart';
import '../widgets/ui/skeleton.dart';
import '../widgets/ui/star_rating.dart';

// Scheda di un film o di una serie: dati TMDB e recensioni della community
class MovieDetailsScreen extends StatefulWidget {
  final Movie movie;

  const MovieDetailsScreen({super.key, required this.movie});

  @override
  State<MovieDetailsScreen> createState() => _MovieDetailsScreenState();
}

class _MovieDetailsScreenState extends State<MovieDetailsScreen> {
  final MovieService _movieService = MovieService();
  final SocialService _socialService = SocialService();
  final WatchlistService _watchlistService = WatchlistService();

  // null finché non so se il titolo è nella lista
  bool? _inWatchlist;
  bool _watchlistBusy = false;

  // Parto dai dati che ho già (dalla Home o dalla ricerca) e li completo
  late Movie _movie = widget.movie;
  late Future<List<FeedPost>> _reviewsFuture;
  late Future<WatchProviders> _providersFuture;

  @override
  void initState() {
    super.initState();
    _loadDetails();
    _reviewsFuture = _loadReviews();
    _providersFuture = _movieService.getProviders(_movie.mediaType, _movie.id);
    _loadWatchlistStatus();
  }

  String? get _userId => context.read<AuthProvider>().user?["id"]?.toString();

  Future<void> _loadWatchlistStatus() async {
    final userId = _userId;
    if (userId == null) return;
    try {
      final inList =
          await _watchlistService.contains(_movie.mediaType, _movie.id);
      if (mounted) setState(() => _inWatchlist = inList);
    } catch (_) {
      // Senza stato il pulsante resta nascosto
    }
  }

  Future<void> _toggleWatchlist() async {
    final userId = _userId;
    final wasIn = _inWatchlist;
    if (userId == null || wasIn == null || _watchlistBusy) return;

    // Aggiornamento immediato, poi conferma dal server
    setState(() {
      _inWatchlist = !wasIn;
      _watchlistBusy = true;
    });

    try {
      if (wasIn) {
        await _watchlistService.remove(_movie.mediaType, _movie.id);
      } else {
        await _watchlistService.add(_movie.mediaType, _movie.id);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _inWatchlist = wasIn);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Lista non aggiornata. Riprova.")),
      );
    } finally {
      if (mounted) setState(() => _watchlistBusy = false);
    }
  }

  Future<void> _loadDetails() async {
    try {
      final full = await _movieService.getMedia(_movie.mediaType, _movie.id);
      if (mounted) setState(() => _movie = full);
    } catch (_) {
      // Restano i dati di partenza
    }
  }

  // Trascina in giù dalla cima: ricarica scheda, recensioni e stato della lista
  Future<void> _refresh() async {
    final reviews = _loadReviews();
    setState(() => _reviewsFuture = reviews);
    await Future.wait([
      _loadDetails(),
      _loadWatchlistStatus(),
      reviews.then((_) {}, onError: (_) {}),
    ]);
  }

  Future<List<FeedPost>> _loadReviews() {
    return _socialService.getMediaReviews(_movie.mediaType, _movie.id);
  }

  Future<void> _openReview() async {
    final published = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ReviewBottomSheet(
        tmdbId: _movie.id,
        mediaType: _movie.mediaType,
        movieTitle: _movie.title,
      ),
    );
    if (published == true && mounted) {
      setState(() {
        _reviewsFuture = _loadReviews();
        // Registrare la visione lo toglie dalla lista "Da vedere"
        if (_inWatchlist == true) _inWatchlist = false;
      });
      WatchlistService.changes.value++;
    }
  }

  @override
  Widget build(BuildContext context) {
    final movie = _movie;

    return PosterTintBuilder(
      posterPath: movie.posterPath,
      builder: (context, tint) {
        return Scaffold(
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            // Trasparente sopra la luce della locandina, scura quando il testo ci scorre sotto
            backgroundColor: WidgetStateColor.resolveWith((states) =>
                states.contains(WidgetState.scrolledUnder)
                    ? AppColors.background.withOpacity(0.94)
                    : Colors.transparent),
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: _openReview,
            backgroundColor: AppColors.accent,
            foregroundColor: AppColors.onAccent,
            shape: const StadiumBorder(),
            icon: const Icon(Icons.edit_note_rounded),
            label: const Text(
              "Registra visione",
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
          ),
          body: Container(
            // La luce della locandina scende dall'alto sulla pagina
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: const Alignment(0, 0.4),
                colors: [
                  Color.alphaBlend(
                    (tint ?? AppColors.background)
                        .withOpacity(tint == null ? 0 : 0.4),
                    AppColors.background,
                  ),
                  AppColors.background,
                ],
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 56, 20, 120),
                  children: [
                    _buildHeader(movie, tint),
                    const SizedBox(height: 24),
                    Text(movie.title, style: AppText.display(32)),
                    if (_inWatchlist != null) ...[
                      const SizedBox(height: 16),
                      _buildWatchlistButton(),
                    ],
                    const SizedBox(height: 28),
                    // Prima la risposta a "posso guardarlo stasera?", poi la trama
                    _buildProviders(),
                    const SizedBox(height: 28),
                    Text("Trama", style: AppText.display(18)),
                    const SizedBox(height: 10),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 620),
                      child: _ExpandableText(
                        movie.overview.isNotEmpty ? movie.overview : "Trama non disponibile.",
                      ),
                    ),
                    const SizedBox(height: 32),
                    if (movie.isTv) SeriesProgressCard(tmdbId: movie.id),
                    const SizedBox(height: 4),
                    _buildReviews(),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildWatchlistButton() {
    final inList = _inWatchlist == true;

    return Align(
      alignment: Alignment.centerLeft,
      child: AnimatedSwitcher(
        duration: AppMotion.of(context, AppMotion.fast),
        child: inList
            ? FilledButton.tonalIcon(
                key: const ValueKey("in"),
                onPressed: _toggleWatchlist,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accent.withOpacity(0.16),
                  foregroundColor: AppColors.accent,
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                ),
                icon: const Icon(Icons.bookmark_rounded, size: 20),
                label: const Text("Nella tua lista"),
              )
            : OutlinedButton.icon(
                key: const ValueKey("out"),
                onPressed: _toggleWatchlist,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                ),
                icon: const Icon(Icons.bookmark_add_outlined, size: 20),
                label: const Text("Da vedere"),
              ),
      ),
    );
  }

  Widget _buildHeader(Movie movie, Color? tint) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        AnimatedContainer(
          duration: AppMotion.of(context, AppMotion.tint),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.poster),
            boxShadow: [
              BoxShadow(
                color: (tint ?? Colors.black).withOpacity(0.45),
                offset: const Offset(0, 14),
                blurRadius: 32,
              ),
            ],
          ),
          child: PosterImage(
            posterPath: movie.posterPath,
            title: movie.title,
            width: 132,
            height: 198,
          ),
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                [
                  movie.typeLabel,
                  if (movie.year.isNotEmpty) movie.year,
                  if (movie.runtime != null && movie.runtime! > 0)
                    movie.isTv ? "episodi da ${movie.runtime} min" : _duration(movie.runtime!),
                ].join(" · "),
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w600,
                  fontFeatures: AppText.tabular,
                ),
              ),
              const SizedBox(height: 10),
              if (movie.voteAverage > 0)
                Row(
                  children: [
                    const Icon(Icons.star_rounded,
                        color: AppColors.accent, size: 20),
                    const SizedBox(width: 4),
                    Text(
                      movie.voteAverage.toStringAsFixed(1).replaceAll(".", ","),
                      style: AppText.display(20)
                          .copyWith(fontFeatures: AppText.tabular),
                    ),
                    const SizedBox(width: 6),
                    const Text(
                      "su TMDB",
                      style:
                          TextStyle(color: AppColors.textFaint, fontSize: 12),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  static String _duration(int minutes) {
    if (minutes < 60) return "$minutes min";
    final m = minutes % 60;
    return m == 0 ? "${minutes ~/ 60} h" : "${minutes ~/ 60} h $m min";
  }

  // Dove vederlo in Italia: abbonamento, noleggio, acquisto (dati JustWatch)
  Widget _buildProviders() {
    return FutureBuilder<WatchProviders>(
      future: _providersFuture,
      builder: (context, snapshot) {
        // Mentre carica o se non risponde, la sezione semplicemente non c'è
        final providers = snapshot.data;
        if (providers == null) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Dove vederlo", style: AppText.display(18)),
            const SizedBox(height: 12),
            if (providers.isEmpty)
              const Text(
                "Al momento non è disponibile in streaming in Italia.",
                style: TextStyle(color: AppColors.textMuted),
              )
            else ...[
              _buildIncluded(providers),
              _providerRow("In abbonamento", providers.streaming),
              _providerRow("A noleggio", providers.rent),
              _providerRow("In acquisto", providers.buy),
            ],
            const SizedBox(height: 4),
            Row(
              children: [
                const Text(
                  "Dati JustWatch",
                  style: TextStyle(color: AppColors.textFaint, fontSize: 12),
                ),
                if (providers.link != null) ...[
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () => launchUrl(
                      Uri.parse(providers.link!),
                      mode: LaunchMode.externalApplication,
                    ),
                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: const Text("Tutte le offerte"),
                  ),
                ],
              ],
            ),
          ],
        );
      },
    );
  }

  // "Incluso nel tuo abbonamento a Netflix": la risposta che conta di più, in evidenza
  Widget _buildIncluded(WatchProviders providers) {
    return ValueListenableBuilder<Set<int>?>(
      valueListenable: UserService.subscriptions,
      builder: (context, subs, _) {
        final mine = providers.streaming.where((p) => (subs ?? {}).contains(p.id)).toList();
        if (mine.isEmpty) return const SizedBox.shrink();
        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.accent.withOpacity(0.12),
            borderRadius: BorderRadius.circular(AppRadius.field),
          ),
          child: Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: AppColors.accent, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  "Incluso nel tuo abbonamento a ${mine.map((p) => p.name).join(" e ")}",
                  style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // "Amazon Prime Video with Ads" accanto a "Amazon Prime Video" è lo stesso servizio: ne tengo uno
  static List<StreamingProvider> _withoutVariants(List<StreamingProvider> list) {
    String base(String name) => name.toLowerCase().replaceAll(RegExp(r"\s+(with ads|con pubblicità)$"), "").trim();
    final names = list.map((p) => p.name.toLowerCase().trim()).toSet();
    return list.where((p) {
      final b = base(p.name);
      return b == p.name.toLowerCase().trim() || !names.contains(b);
    }).toList();
  }

  Widget _providerRow(String label, List<StreamingProvider> list) {
    if (list.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 116,
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                label,
                style: const TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          Expanded(child: ProviderLogos(providers: _withoutVariants(list), size: 32, max: 8)),
        ],
      ),
    );
  }

  Widget _buildReviews() {
    return FutureBuilder<List<FeedPost>>(
      future: _reviewsFuture,
      builder: (context, snapshot) {
        final title = Text("Recensioni", style: AppText.display(22));

        // Il backend le ordina per Mi piace + commenti: lo dico solo se c'è più di una recensione
        final orderHint = (snapshot.data?.length ?? 0) > 1
            ? const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  "Prima le più apprezzate, per Mi piace e commenti",
                  style: TextStyle(color: AppColors.textFaint, fontSize: 13),
                ),
              )
            : const SizedBox.shrink();

        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title,
              const SizedBox(height: 16),
              const Skeleton(height: 120, radius: AppRadius.card),
            ],
          );
        }

        if (snapshot.hasError) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title,
              MessageState(
                icon: Icons.cloud_off_rounded,
                title: "Recensioni non disponibili",
                actionLabel: "Riprova",
                onAction: () => setState(() => _reviewsFuture = _loadReviews()),
                isError: true,
              ),
            ],
          );
        }

        final reviews = snapshot.data ?? [];
        final rated = reviews.where((r) => r.rating > 0).toList();
        final average = rated.isEmpty
            ? null
            : rated.map((r) => r.rating).reduce((a, b) => a + b) / rated.length;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            title,
            const SizedBox(height: 8),
            if (average != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Row(
                  children: [
                    StarRating(rating: (average * 2).round() / 2, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      "${formatRating(double.parse(average.toStringAsFixed(1)))} su TwoSeats · "
                      "${reviews.length == 1 ? "1 visione" : "${reviews.length} visioni"}",
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontFeatures: AppText.tabular,
                      ),
                    ),
                  ],
                ),
              ),
            orderHint,
            if (reviews.isEmpty)
              const MessageState(
                icon: Icons.rate_review_outlined,
                title: "Nessuna recensione",
                message: "Registra la tua visione e scrivi la prima.",
              )
            else
              for (final post in reviews)
                FeedPostCard(
                  key: ValueKey(post.logId),
                  post: post,
                  showMovie: false,
                  onChanged: () => setState(() => _reviewsFuture = _loadReviews()),
                ),
          ],
        );
      },
    );
  }
}

// Trama lunga: le prime righe e "Leggi tutto", per non spingere giù il resto della scheda
class _ExpandableText extends StatefulWidget {
  final String text;

  const _ExpandableText(this.text);

  @override
  State<_ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<_ExpandableText> {
  static const int _lines = 5;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(color: AppColors.textBody, fontSize: 16, height: 1.6);
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          maxLines: _lines,
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: constraints.maxWidth);
        final long = painter.didExceedMaxLines;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedSize(
              duration: AppMotion.of(context, AppMotion.fast),
              curve: AppMotion.easeOut,
              alignment: Alignment.topCenter,
              child: Text(
                widget.text,
                style: style,
                maxLines: _expanded ? null : _lines,
                overflow: _expanded ? TextOverflow.visible : TextOverflow.ellipsis,
              ),
            ),
            if (long)
              TextButton(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: () => setState(() => _expanded = !_expanded),
                child: Text(_expanded ? "Mostra meno" : "Leggi tutto"),
              ),
          ],
        );
      },
    );
  }
}
