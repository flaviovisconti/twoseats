import 'dart:async';
import 'package:flutter/material.dart';
import '../models/movie.dart';
import '../models/watch_providers.dart';
import '../services/match_service.dart';
import '../services/movie_service.dart';
import '../services/user_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/common.dart';
import '../widgets/ui/poster_image.dart';
import '../widgets/ui/poster_tint.dart';
import '../widgets/ui/pressable.dart';
import '../widgets/ui/provider_logos.dart';
import 'main_screen.dart';
import 'movie_details_screen.dart';
import 'swipe_screen.dart';

// Fine del round: i titoli che piacciono a tutti, quelli che piacciono alla maggioranza,
// e "Lo guardiamo" per scegliere cosa vedere
class ResultsScreen extends StatefulWidget {
  final MatchStatus status;
  final List<Movie> movies; // tutti i titoli del round
  final String roomCode;

  const ResultsScreen({
    super.key,
    required this.status,
    required this.movies,
    required this.roomCode,
  });

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  final MatchService _matchService = MatchService();
  late MatchStatus _status = widget.status;
  bool _startingRound = false;
  String? _picking;
  Timer? _polling;

  @override
  void initState() {
    super.initState();
    // La scelta può farla chiunque nella stanza: la controllo finché non arriva
    if (_status.pickedTmdbId == null) {
      _polling = Timer.periodic(const Duration(seconds: 5), (_) async {
        try {
          final status = await _matchService.getResult(widget.roomCode);
          if (!mounted || status.round != _status.round) return;
          setState(() => _status = status);
          if (status.pickedTmdbId != null) _polling?.cancel();
        } catch (_) {
          // Riprovo al giro successivo
        }
      });
    }
  }

  @override
  void dispose() {
    _polling?.cancel();
    super.dispose();
  }

  List<Movie> _moviesFor(List<String> ids) {
    final byId = {for (final m in widget.movies) m.id: m};
    return ids.map((id) => byId[id]).whereType<Movie>().toList();
  }

  void _goHome() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const MainScreen()),
      (route) => false,
    );
  }

  // Nuovo round nella stessa stanza, con titoli diversi. Se qualcuno l'ha già
  // chiesto, il server ci fa entrare nel suo invece di crearne un altro
  Future<void> _nextRound() async {
    setState(() => _startingRound = true);
    try {
      final round = await _matchService.nextRound(widget.roomCode, _status.round);
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => SwipeScreen(roomCode: widget.roomCode, initialRound: round),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _startingRound = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  Future<void> _pick(Movie movie) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Guardate ${movie.title}?"),
        content: const Text(
          "Finisce nel diario di chi ha votato. Dopo la visione ognuno riceve un avviso per dargli un voto.",
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Annulla")),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text("Lo guardiamo")),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _picking = movie.id);
    try {
      final status = await _matchService.pick(widget.roomCode, movie.id);
      if (!mounted) return;
      _polling?.cancel();
      setState(() => _status = status);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
      // Forse l'ha già scelto qualcun altro: aggiorno
      _matchService.getResult(widget.roomCode).then((s) {
        if (mounted) setState(() => _status = s);
      }).catchError((_) {});
    } finally {
      if (mounted) setState(() => _picking = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = _moviesFor(_status.matchedTmdbIds);
    final majority = _moviesFor(_status.majorityTmdbIds);
    final picked = _status.pickedTmdbId == null
        ? null
        : widget.movies.where((m) => m.id == _status.pickedTmdbId).firstOrNull;
    final nothing = all.isEmpty && majority.isEmpty;
    final group = _status.participants > 2;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
          children: [
            Text(
              nothing ? "Nessun titolo in comune" : (group ? "Titoli in comune" : "Vi piacciono"),
              style: AppText.display(34),
            ),
            const SizedBox(height: 8),
            Text(
              nothing
                  ? "Questa volta i gusti non si sono incrociati. Fate un altro round con titoli nuovi."
                  : "Hanno votato in ${_status.participants}. Scegliete cosa guardare con \"Lo guardiamo\".",
              style: const TextStyle(color: AppColors.textMuted, fontSize: 16, height: 1.45),
            ),
            if (picked != null) ...[
              const SizedBox(height: 20),
              _PickedBanner(movie: picked),
            ],
            if (all.isNotEmpty) ...[
              _sectionTitle(group ? "Piacciono a tutti" : "Piacciono a entrambi"),
              _grid(all, null, picked),
            ],
            if (majority.isNotEmpty) ...[
              _sectionTitle("Piacciono alla maggioranza"),
              _grid(majority, _status.participants, picked),
            ],
            if (!nothing)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  "Disponibilità in Italia: dati JustWatch",
                  style: TextStyle(color: AppColors.textFaint, fontSize: 12),
                ),
              ),
            const SizedBox(height: 24),
            if (nothing)
              LoadingFilledButton(
                label: "Nuovo round",
                icon: Icons.refresh_rounded,
                isLoading: _startingRound,
                onPressed: _nextRound,
              )
            else
              OutlinedButton(
                onPressed: _startingRound ? null : _nextRound,
                child: const Text("Nuovo round"),
              ),
            const SizedBox(height: 8),
            nothing
                ? OutlinedButton(onPressed: _goHome, child: const Text("Torna alla home"))
                : FilledButton(onPressed: _goHome, child: const Text("Torna alla home")),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 28, 0, 14),
        child: Text(text, style: AppText.display(20)),
      );

  // total != null: titoli della maggioranza, con "2 su 3"
  Widget _grid(List<Movie> movies, int? total, Movie? picked) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 160,
        crossAxisSpacing: 14,
        mainAxisSpacing: 20,
        childAspectRatio: 0.38,
      ),
      itemCount: movies.length,
      itemBuilder: (context, index) {
        final movie = movies[index];
        return _ResultTile(
          movie: movie,
          likes: total == null ? null : "${_status.likeCounts[movie.id] ?? 0} su $total",
          picked: picked?.id == movie.id,
          canPick: picked == null,
          picking: _picking == movie.id,
          onPick: _picking == null ? () => _pick(movie) : null,
        );
      },
    );
  }
}

// "Stasera guardate…": il titolo scelto, in evidenza
class _PickedBanner extends StatelessWidget {
  final Movie movie;

  const _PickedBanner({required this.movie});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => MovieDetailsScreen(movie: movie)),
      ),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.accent.withOpacity(0.12),
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.accent),
        ),
        child: Row(
          children: [
            PosterImage(posterPath: movie.posterPath, title: movie.title, width: 56, height: 84, size: "w185"),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Stasera guardate",
                      style: TextStyle(color: AppColors.accent, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(movie.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.display(20)),
                  const SizedBox(height: 4),
                  const Text(
                    "È nel diario di tutti: dopo la visione arriva l'avviso per votarlo.",
                    style: TextStyle(color: AppColors.textMuted, fontSize: 13, height: 1.4),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResultTile extends StatefulWidget {
  final Movie movie;
  final String? likes;
  final bool picked;
  final bool canPick;
  final bool picking;
  final VoidCallback? onPick;

  const _ResultTile({
    required this.movie,
    required this.likes,
    required this.picked,
    required this.canPick,
    required this.picking,
    required this.onPick,
  });

  @override
  State<_ResultTile> createState() => _ResultTileState();
}

class _ResultTileState extends State<_ResultTile> {
  late final Future<WatchProviders> _providers =
      MovieService().getProviders(widget.movie.mediaType, widget.movie.id);

  @override
  Widget build(BuildContext context) {
    final movie = widget.movie;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Pressable(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => MovieDetailsScreen(movie: movie)),
          ),
          child: AspectRatio(
            aspectRatio: 2 / 3,
            child: PosterTintBuilder(
              posterPath: movie.posterPath,
              builder: (context, tint) => DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.poster),
                  border: widget.picked ? Border.all(color: AppColors.accent, width: 2) : null,
                  boxShadow: [
                    BoxShadow(
                      color: (tint ?? Colors.black).withOpacity(0.4),
                      offset: const Offset(0, 10),
                      blurRadius: 24,
                    ),
                  ],
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    PosterImage(posterPath: movie.posterPath, title: movie.title),
                    if (widget.likes != null)
                      Positioned(
                        left: 6,
                        top: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: const ShapeDecoration(
                            color: Color(0xE6141210),
                            shape: StadiumBorder(),
                          ),
                          child: Text(
                            widget.likes!,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              fontFeatures: AppText.tabular,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          movie.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 13,
            height: 1.3,
          ),
        ),
        const SizedBox(height: 8),
        // Dove vederlo stasera: solo le piattaforme in abbonamento
        FutureBuilder<WatchProviders>(
          future: _providers,
          builder: (context, snapshot) {
            final providers = snapshot.data;
            if (providers == null) return const SizedBox.shrink();
            if (providers.streaming.isEmpty) {
              return const Text(
                "Non in abbonamento",
                style: TextStyle(color: AppColors.textFaint, fontSize: 12),
              );
            }
            final mine = UserService.subscriptions.value ?? {};
            final included = providers.streaming.any((p) => mine.contains(p.id));
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ProviderLogos(providers: providers.streaming, size: 24, max: 3),
                if (included)
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Text(
                      "Nei tuoi abbonamenti",
                      style: TextStyle(color: AppColors.accent, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
              ],
            );
          },
        ),
        const Spacer(),
        if (widget.picked)
          const Text("Scelto", style: TextStyle(color: AppColors.accent, fontWeight: FontWeight.w700))
        else if (widget.canPick)
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonal(
              onPressed: widget.onPick,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: widget.picking
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text("Lo guardiamo", style: TextStyle(fontSize: 13)),
            ),
          ),
      ],
    );
  }
}
