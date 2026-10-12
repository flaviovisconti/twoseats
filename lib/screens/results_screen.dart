import 'package:flutter/material.dart';
import '../models/movie.dart';
import '../models/watch_providers.dart';
import '../services/match_service.dart';
import '../services/movie_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/common.dart';
import '../widgets/ui/poster_image.dart';
import '../widgets/ui/poster_tint.dart';
import '../widgets/ui/pressable.dart';
import '../widgets/ui/provider_logos.dart';
import 'main_screen.dart';
import 'movie_details_screen.dart';
import 'swipe_screen.dart';

class ResultsScreen extends StatefulWidget {
  final List<Movie> matchedMovies;
  final String roomCode;
  final int round;

  const ResultsScreen({
    super.key,
    required this.matchedMovies,
    required this.roomCode,
    required this.round,
  });

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  final MatchService _matchService = MatchService();
  bool _startingRound = false;

  void _goHome() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const MainScreen()),
      (route) => false,
    );
  }

  // Nuovo round nella stessa stanza, con titoli diversi. Se l'altra persona l'ha
  // già chiesto, il server ci fa entrare nel suo invece di crearne un altro
  Future<void> _nextRound() async {
    setState(() => _startingRound = true);
    try {
      final round = await _matchService.nextRound(widget.roomCode, widget.round);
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

  @override
  Widget build(BuildContext context) {
    final count = widget.matchedMovies.length;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                count == 0 ? "Nessun titolo in comune" : "Titoli in comune",
                style: AppText.display(34),
              ),
              const SizedBox(height: 8),
              Text(
                count == 0
                    ? "Questa volta i gusti non si sono incrociati. Fate un altro round con titoli nuovi."
                    : count == 1
                        ? "C'è un titolo che piace a entrambi."
                        : "Ci sono $count titoli che piacciono a entrambi.",
                style: const TextStyle(color: AppColors.textMuted, fontSize: 16, height: 1.45),
              ),
              const SizedBox(height: 24),
              Expanded(
                child: count == 0
                    ? const SizedBox.shrink()
                    : GridView.builder(
                        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 160,
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 20,
                          childAspectRatio: 0.45,
                        ),
                        itemCount: count,
                        itemBuilder: (context, index) =>
                            _ResultTile(movie: widget.matchedMovies[index]),
                      ),
              ),
              if (count > 0)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    "Disponibilità in Italia: dati JustWatch",
                    style: TextStyle(color: AppColors.textFaint, fontSize: 11),
                  ),
                ),
              const SizedBox(height: 12),
              // Senza titoli in comune il passo naturale è un altro round
              SizedBox(
                width: double.infinity,
                child: count == 0
                    ? LoadingFilledButton(
                        label: "Nuovo round",
                        icon: Icons.refresh_rounded,
                        isLoading: _startingRound,
                        onPressed: _nextRound,
                      )
                    : OutlinedButton(
                        onPressed: _startingRound ? null : _nextRound,
                        child: const Text("Nuovo round"),
                      ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: count == 0
                    ? OutlinedButton(onPressed: _goHome, child: const Text("Torna alla home"))
                    : FilledButton(onPressed: _goHome, child: const Text("Torna alla home")),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultTile extends StatefulWidget {
  final Movie movie;

  const _ResultTile({required this.movie});

  @override
  State<_ResultTile> createState() => _ResultTileState();
}

class _ResultTileState extends State<_ResultTile> {
  late final Future<WatchProviders> _providers =
      MovieService().getProviders(widget.movie.mediaType, widget.movie.id);

  @override
  Widget build(BuildContext context) {
    final movie = widget.movie;

    return Pressable(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => MovieDetailsScreen(movie: movie)),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 2 / 3,
            child: PosterTintBuilder(
              posterPath: movie.posterPath,
              builder: (context, tint) => DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.poster),
                  boxShadow: [
                    BoxShadow(
                      color: (tint ?? Colors.black).withOpacity(0.4),
                      offset: const Offset(0, 10),
                      blurRadius: 24,
                    ),
                  ],
                ),
                child: PosterImage(
                  posterPath: movie.posterPath,
                  title: movie.title,
                  width: double.infinity,
                  height: double.infinity,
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
                  style: TextStyle(color: AppColors.textFaint, fontSize: 11),
                );
              }
              return ProviderLogos(providers: providers.streaming, size: 24, max: 3);
            },
          ),
        ],
      ),
    );
  }
}
