import 'package:flutter/material.dart';
import '../../models/watch_providers.dart';
import '../../theme/app_theme.dart';

// Piccoli loghi delle piattaforme (Netflix, Prime Video, ...)
class ProviderLogos extends StatelessWidget {
  final List<StreamingProvider> providers;
  final double size;
  final int max;

  const ProviderLogos({super.key, required this.providers, this.size = 28, this.max = 4});

  @override
  Widget build(BuildContext context) {
    final shown = providers.where((p) => p.logoPath != null).take(max).toList();
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final p in shown)
          Tooltip(
            message: p.name,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(size * 0.25),
              child: Image.network(
                "https://image.tmdb.org/t/p/w92${p.logoPath}",
                width: size,
                height: size,
                semanticLabel: p.name,
                errorBuilder: (_, __, ___) => Container(
                  width: size,
                  height: size,
                  color: AppColors.surfaceHighest,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
