import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../theme/app_theme.dart';

// Struttura comune di accesso e registrazione: il fascio di luce del proiettore
// che arriva dall'alto a destra, il titolo e il modulo
class AuthLayout extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> children;
  final bool showBack;

  const AuthLayout({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    this.showBack = false,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: showBack ? AppBar(backgroundColor: Colors.transparent) : null,
      extendBodyBehindAppBar: true,
      body: CustomPaint(
        painter: const _ProjectorBeam(),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: SvgPicture.asset(
                        "assets/images/twoseats_mark.svg",
                        height: 44,
                        semanticsLabel: "TwoSeats",
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(title, style: AppText.display(40)),
                    const SizedBox(height: 10),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 16,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 36),
                    ...children,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Errore mostrato sotto il modulo, con icona, sempre leggibile
class FormErrorText extends StatelessWidget {
  final String message;

  const FormErrorText(this.message, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline_rounded,
              color: AppColors.error, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: AppColors.error, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

// Il fascio del proiettore: un cono di luce ambra che entra dall'alto a destra e si apre
// verso il basso a sinistra, sfumando nel buio della sala
class _ProjectorBeam extends CustomPainter {
  const _ProjectorBeam();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final apex = Offset(w + 24, -24);
    final beam = Path()
      ..moveTo(apex.dx, apex.dy)
      ..lineTo(-w * 0.15, h * 0.42)
      ..lineTo(-w * 0.05, h * 0.78)
      ..close();
    final paint = Paint()
      ..shader = ui.Gradient.linear(
        apex,
        Offset(0, h * 0.6),
        [AppColors.accent.withOpacity(0.20), AppColors.accent.withOpacity(0.0)],
      )
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 40);
    canvas.drawPath(beam, paint);
    // La lampada: un punto più caldo dove nasce il fascio
    canvas.drawCircle(
      Offset(w, 0),
      120,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(w, 0),
          120,
          [AppColors.accent.withOpacity(0.22), AppColors.accent.withOpacity(0.0)],
        ),
    );
  }

  @override
  bool shouldRepaint(covariant _ProjectorBeam oldDelegate) => false;
}
