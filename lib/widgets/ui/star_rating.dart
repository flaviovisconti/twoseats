import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

// Voto in stelle (0-5, mezze stelle comprese), in sola lettura
class StarRating extends StatelessWidget {
  final double rating;
  final double size;

  const StarRating({super.key, required this.rating, this.size = 16});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: "Voto ${_format(rating)} su 5",
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(5, (index) {
            return Icon(
              _iconFor(index, rating),
              size: size,
              color: index < rating ? AppColors.accent : AppColors.lineStrong,
            );
          }),
        ),
      ),
    );
  }
}

// Selettore del voto: si tocca o si trascina sulle stelle,
// la metà sinistra di una stella vale mezzo punto
class StarRatingInput extends StatelessWidget {
  final double value;
  final ValueChanged<double> onChanged;
  final double size;

  const StarRatingInput({
    super.key,
    required this.value,
    required this.onChanged,
    this.size = 40,
  });

  void _update(double dx, double width) {
    final raw = (dx / width * 5).clamp(0.0, 5.0);
    // Arrotondo per eccesso alla mezza stella (minimo mezza stella)
    final stepped = (raw * 2).ceil() / 2;
    final result = stepped < 0.5 ? 0.5 : stepped;
    if (result != value) onChanged(result);
  }

  @override
  Widget build(BuildContext context) {
    final width = size * 5;

    return Semantics(
      label: "Voto",
      value: "${_format(value)} su 5",
      increasedValue: "${_format((value + 0.5).clamp(0.5, 5))} su 5",
      decreasedValue: "${_format((value - 0.5).clamp(0.5, 5))} su 5",
      onIncrease: () => onChanged((value + 0.5).clamp(0.5, 5)),
      onDecrease: () => onChanged((value - 0.5).clamp(0.5, 5)),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (details) => _update(details.localPosition.dx, width),
        onHorizontalDragUpdate: (details) =>
            _update(details.localPosition.dx, width),
        child: SizedBox(
          width: width,
          height: size + 8,
          child: Row(
            children: List.generate(5, (index) {
              return Icon(
                _iconFor(index, value),
                size: size,
                color: index < value ? AppColors.accent : AppColors.lineStrong,
              );
            }),
          ),
        ),
      ),
    );
  }
}

IconData _iconFor(int index, double rating) {
  if (index < rating.floor()) return Icons.star_rounded;
  if (index < rating) return Icons.star_half_rounded;
  return Icons.star_outline_rounded;
}

String _format(double value) {
  return value % 1 == 0
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1).replaceAll(".", ",");
}

// Testo del voto da mostrare accanto alle stelle (es. "3,5")
String formatRating(double value) => _format(value);
