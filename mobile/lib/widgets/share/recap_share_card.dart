import 'package:flutter/material.dart';
import '../../models/year_recap.dart';
import '../../theme/app_theme.dart';
import '../ui/poster_image.dart';
import 'share_preview_screen.dart';

// Il riepilogo dell'anno come immagine da storia
class RecapShareCard extends StatelessWidget {
  final YearRecap recap;

  const RecapShareCard({super.key, required this.recap});

  @override
  Widget build(BuildContext context) {
    final hours = recap.totalMinutes ~/ 60;
    final top = recap.topRated.take(3).toList();

    return ShareBackdrop(
      posterPath: top.isNotEmpty ? top.first.posterPath : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 36, 28, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Il mio", style: AppText.display(22).copyWith(color: AppColors.textMuted)),
            Text(
              "${recap.year}",
              style: AppText.display(84, weight: FontWeight.w800).copyWith(
                color: AppColors.accent,
                height: 0.95,
                fontFeatures: AppText.tabular,
              ),
            ),
            Text("al cinema e sul divano", style: AppText.display(22)),
            const SizedBox(height: 28),
            Row(
              children: [
                _figure("${recap.titles}", recap.titles == 1 ? "visione" : "visioni"),
                _figure(hours > 0 ? "$hours h" : "-", "di film"),
                _figure(
                  recap.averageRating == null
                      ? "-"
                      : recap.averageRating!.toStringAsFixed(1).replaceAll(".", ","),
                  "voto medio",
                ),
              ],
            ),
            const SizedBox(height: 22),
            if (recap.topGenres.isNotEmpty)
              _line("Genere preferito", recap.topGenres.first.name),
            if (recap.topDirector != null) _line("Regista più visto", recap.topDirector!.name),
            if (recap.fromMatch > 0) _line("Scelti con il Match", "${recap.fromMatch}"),
            const Spacer(),
            if (top.isNotEmpty) ...[
              const Text(
                "I voti più alti",
                style: TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w600, fontSize: 13),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final t in top)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: PosterImage(posterPath: t.posterPath, title: t.title, width: 84, height: 126),
                    ),
                ],
              ),
              const SizedBox(height: 20),
            ],
            ShareSignature(username: recap.username),
          ],
        ),
      ),
    );
  }

  Widget _figure(String value, String label) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: AppText.display(28).copyWith(fontFeatures: AppText.tabular)),
          Text(label, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _line(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Text("$label  ", style: const TextStyle(color: AppColors.textMuted, fontSize: 14)),
          Expanded(
            child: Text(
              value,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }
}
