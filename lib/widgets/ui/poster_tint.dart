import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

// Estrae dalla locandina il suo colore dominante, come la luce dello schermo
// che si riflette sul pubblico. Il risultato viene salvato per non ricalcolarlo.
class PosterTint {
  static const String _smallPosterUrl = "https://image.tmdb.org/t/p/w92";
  static final Map<String, Future<Color?>> _cache = {};

  static Future<Color?> of(String? posterPath) {
    if (posterPath == null || posterPath.isEmpty) return Future.value(null);
    return _cache.putIfAbsent(
      posterPath,
      () => _compute("$_smallPosterUrl$posterPath"),
    );
  }

  static Future<Color?> _compute(String url) async {
    final completer = Completer<ui.Image>();
    final stream = NetworkImage(url).resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener(
      (info, _) {
        if (!completer.isCompleted) completer.complete(info.image.clone());
      },
      onError: (error, _) {
        if (!completer.isCompleted) completer.completeError(error);
      },
    );
    stream.addListener(listener);

    try {
      final image = await completer.future.timeout(const Duration(seconds: 10));
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      if (data == null) return null;
      return _dominantColor(data);
    } catch (_) {
      // Se l'immagine non si può leggere la card resta semplicemente neutra
      return null;
    } finally {
      stream.removeListener(listener);
    }
  }

  // Media delle tinte pesata per saturazione e luminosità:
  // i colori vivi della locandina contano più dei neri e dei bianchi
  static Color? _dominantColor(ByteData data) {
    double x = 0, y = 0, saturationSum = 0, weightSum = 0;

    for (int i = 0; i + 3 < data.lengthInBytes; i += 4 * 3) {
      final color = Color.fromARGB(
        255,
        data.getUint8(i),
        data.getUint8(i + 1),
        data.getUint8(i + 2),
      );
      final hsv = HSVColor.fromColor(color);
      if (hsv.value < 0.15 || hsv.saturation < 0.12) continue;

      final weight = hsv.saturation * hsv.value;
      final radians = hsv.hue * math.pi / 180;
      x += math.cos(radians) * weight;
      y += math.sin(radians) * weight;
      saturationSum += hsv.saturation * weight;
      weightSum += weight;
    }

    if (weightSum < 1) return null;

    final hue = (math.atan2(y, x) * 180 / math.pi + 360) % 360;
    final saturation = (saturationSum / weightSum).clamp(0.35, 0.7);
    return HSLColor.fromAHSL(1, hue, saturation, 0.45).toColor();
  }
}

// Costruisce il figlio con la tinta della locandina, che arriva con una
// dissolvenza breve. Finché non è pronta, tint vale null e la UI resta neutra.
class PosterTintBuilder extends StatelessWidget {
  final String? posterPath;
  final Widget Function(BuildContext context, Color? tint) builder;

  const PosterTintBuilder({
    super.key,
    required this.posterPath,
    required this.builder,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Color?>(
      future: PosterTint.of(posterPath),
      builder: (context, snapshot) {
        final tint = snapshot.data;
        // Nessun colore (ancora in arrivo o non estraibile): niente animazione,
        // un'animazione senza valore finale manda Flutter in errore
        if (tint == null) return builder(context, null);

        return TweenAnimationBuilder<Color?>(
          tween: ColorTween(begin: tint.withOpacity(0), end: tint),
          duration: AppMotion.of(context, AppMotion.tint),
          curve: AppMotion.easeOut,
          builder: (context, tint, _) => builder(context, tint),
        );
      },
    );
  }
}
