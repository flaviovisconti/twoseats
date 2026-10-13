import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

// Icona del Match disegnata per TwoSeats: le due poltrone del logo.
// Prende colore e misura dall'IconTheme, come le icone normali (barra di navigazione, pulsanti)
class MatchIcon extends StatelessWidget {
  final bool filled;

  const MatchIcon({super.key, this.filled = false});

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final size = theme.size ?? 24;
    return SvgPicture.asset(
      filled ? "assets/images/icon_match_filled.svg" : "assets/images/icon_match_outline.svg",
      width: size,
      height: size,
      excludeFromSemantics: true,
      colorFilter: ColorFilter.mode(theme.color ?? Colors.white, BlendMode.srcIn),
    );
  }
}
