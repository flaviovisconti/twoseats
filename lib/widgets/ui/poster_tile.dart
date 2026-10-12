import 'package:flutter/material.dart';
import '../../models/movie.dart';
import '../../screens/movie_details_screen.dart';
import '../../theme/app_theme.dart';
import 'poster_image.dart';
import 'pressable.dart';

// Locandina con titolo e anno: tocca per aprire la scheda
class PosterTile extends StatelessWidget {
  final Movie movie;
  final double width;
  final double height;
  final bool showType;

  // Chiamato dopo essere tornati dalla scheda (es. per ricaricare una lista)
  final VoidCallback? onReturn;

  const PosterTile({
    super.key,
    this.onReturn,
    required this.movie,
    required this.width,
    required this.height,
    required this.showType,
  });

  @override
  Widget build(BuildContext context) {
    // La nota (es. "Su Netflix", "S2 · E5") vale più di tipo e anno
    final meta = movie.note ??
        [if (showType) movie.typeLabel, if (movie.year.isNotEmpty) movie.year].join(" · ");

    return Pressable(
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => MovieDetailsScreen(movie: movie)),
        );
        onReturn?.call();
      },
      child: SizedBox(
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PosterImage(
              posterPath: movie.posterPath,
              title: movie.title,
              width: width,
              height: height,
            ),
            const SizedBox(height: 8),
            Text(
              movie.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            if (meta.isNotEmpty)
              Text(
                meta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: movie.note != null ? AppColors.accent : AppColors.textFaint,
                  fontSize: 12,
                  fontWeight: movie.note != null ? FontWeight.w600 : FontWeight.w400,
                  fontFeatures: AppText.tabular,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

