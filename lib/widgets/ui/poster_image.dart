import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

// Locandina TMDB con dissolvenza all'arrivo e un ripiego col titolo
// quando l'immagine manca o non si carica
class PosterImage extends StatelessWidget {
  final String? posterPath;
  final String? title;
  final double? width;
  final double? height;
  final double radius;
  final String size;

  const PosterImage({
    super.key,
    required this.posterPath,
    this.title,
    this.width,
    this.height,
    this.radius = AppRadius.poster,
    this.size = "w342",
  });

  @override
  Widget build(BuildContext context) {
    final hasPoster = posterPath != null && posterPath!.isNotEmpty;

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: height,
        child: hasPoster
            ? Image.network(
                "https://image.tmdb.org/t/p/$size$posterPath",
                fit: BoxFit.cover,
                frameBuilder: (context, child, frame, loadedSync) {
                  if (loadedSync) return child;
                  return AnimatedOpacity(
                    opacity: frame == null ? 0 : 1,
                    duration: AppMotion.of(context, AppMotion.fast),
                    curve: AppMotion.easeOut,
                    child: Container(
                      color: AppColors.surfaceHighest,
                      child: child,
                    ),
                  );
                },
                errorBuilder: (context, error, stackTrace) => _fallback(),
              )
            : _fallback(),
      ),
    );
  }

  Widget _fallback() {
    return Container(
      color: AppColors.surfaceHighest,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(8),
      child: title == null
          ? const Icon(Icons.movie_outlined, color: AppColors.textFaint)
          : Text(
              title!,
              textAlign: TextAlign.center,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
    );
  }
}
