import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';
import '../../theme/app_theme.dart';
import '../ui/common.dart';

// Anteprima di un'immagine da condividere (formato storia 9:16) con il pulsante "Condividi".
// La card è disegnata a 360x640 e salvata a 1080x1920
class SharePreviewScreen extends StatefulWidget {
  final Widget card;
  final String fileName;
  final String shareText;

  const SharePreviewScreen({
    super.key,
    required this.card,
    required this.fileName,
    required this.shareText,
  });

  static const Size cardSize = Size(360, 640);

  @override
  State<SharePreviewScreen> createState() => _SharePreviewScreenState();
}

class _SharePreviewScreenState extends State<SharePreviewScreen> {
  final GlobalKey _boundaryKey = GlobalKey();
  bool _sharing = false;

  Future<void> _share() async {
    setState(() => _sharing = true);
    try {
      final boundary = _boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (bytes == null) throw Exception("Immagine vuota");

      await Share.shareXFiles(
        [XFile.fromData(bytes.buffer.asUint8List(), mimeType: "image/png", name: widget.fileName)],
        text: widget.shareText,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Immagine non condivisa. Riprova.")),
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Condividi")),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                child: FittedBox(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      boxShadow: const [
                        BoxShadow(color: Colors.black54, blurRadius: 32, offset: Offset(0, 16)),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      child: RepaintBoundary(
                        key: _boundaryKey,
                        // Stessa resa per tutti, qualunque sia la dimensione del testo impostata
                        child: MediaQuery(
                          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
                          child: SizedBox.fromSize(size: SharePreviewScreen.cardSize, child: widget.card),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: LoadingFilledButton(
                  label: "Condividi immagine",
                  icon: Icons.ios_share_rounded,
                  isLoading: _sharing,
                  onPressed: _share,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Sfondo comune delle card: la locandina sfocata e scurita
class ShareBackdrop extends StatelessWidget {
  final String? posterPath;
  final Widget child;

  const ShareBackdrop({super.key, required this.posterPath, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: AppColors.background),
        if (posterPath != null && posterPath!.isNotEmpty)
          ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: 28, sigmaY: 28),
            child: Image.network(
              "https://image.tmdb.org/t/p/w342$posterPath",
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x55141210), Color(0xCC141210), Color(0xFF141210)],
              stops: [0, 0.55, 1],
            ),
          ),
        ),
        child,
      ],
    );
  }
}

// Firma in basso: "@utente su Cinemapp"
class ShareSignature extends StatelessWidget {
  final String username;

  const ShareSignature({super.key, required this.username});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            "@$username",
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ),
        Text("Cinemapp", style: AppText.display(18).copyWith(color: AppColors.accent)),
      ],
    );
  }
}
