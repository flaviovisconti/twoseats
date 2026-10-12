import 'package:flutter/material.dart';
import '../models/movie.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/poster_image.dart';
import '../widgets/ui/poster_tint.dart';
import '../widgets/ui/pressable.dart';
import 'main_screen.dart';
import 'movie_details_screen.dart';

class ResultsScreen extends StatelessWidget {
  final List<Movie> matchedMovies;

  const ResultsScreen({super.key, required this.matchedMovies});

  void _goHome(BuildContext context) {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const MainScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = matchedMovies.length;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                count == 0 ? "Nessun film in comune" : "Film in comune",
                style: AppText.display(34),
              ),
              const SizedBox(height: 8),
              Text(
                count == 0
                    ? "Questa volta i gusti non si sono incrociati. Provate un altro round."
                    : count == 1
                        ? "C'è un film che piace a entrambi."
                        : "Ci sono $count film che piacciono a entrambi.",
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 16,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 24),
              Expanded(
                child: count == 0
                    ? const SizedBox.shrink()
                    : GridView.builder(
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 160,
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 20,
                          childAspectRatio: 0.52,
                        ),
                        itemCount: count,
                        itemBuilder: (context, index) {
                          final movie = matchedMovies[index];
                          return _ResultTile(movie: movie);
                        },
                      ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => _goHome(context),
                  child: const Text("Torna alla home"),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  final Movie movie;

  const _ResultTile({required this.movie});

  @override
  Widget build(BuildContext context) {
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
          Expanded(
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
        ],
      ),
    );
  }
}
