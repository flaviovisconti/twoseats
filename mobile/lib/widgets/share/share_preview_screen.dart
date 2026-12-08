import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';
import '../../theme/app_theme.dart';
import '../ui/common.dart';


// Anteprima di un'immagine da condividere (formato storia 9:16) con "Condividi" e "Salva".
// La card è disegnata a 360x640 e salvata a 1080x1920.
// L'immagine si prepara appena la card è pronta: nei browser dei telefoni la condivisione
// si apre solo subito dopo il tocco, senza attese in mezzo
class SharePreviewScreen extends StatefulWidget {
  final Widget card;
  final String fileName;
  final String shareText;

  // Immagini da scaricare prima di "fotografare" la card (locandine)
  final List<String> imageUrls;

  const SharePreviewScreen({
    super.key,
    required this.card,
    required this.fileName,
    required this.shareText,
    this.imageUrls = const [],
  });

  static const Size cardSize = Size(360, 640);

  @override
  State<SharePreviewScreen> createState() => _SharePreviewScreenState();
}

class _SharePreviewScreenState extends State<SharePreviewScreen> {
  final GlobalKey _boundaryKey = GlobalKey();
  Uint8List? _png;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _prepare());
  }

  // Aspetta le locandine, poi disegna la card in PNG
  Future<void> _prepare() async {
    try {
      await Future.wait(widget.imageUrls.map((url) => precacheImage(NetworkImage(url), context)))
          .timeout(const Duration(seconds: 8), onTimeout: () => []);
      // Un paio di frame per far comparire le immagini appena arrivate
      await Future.delayed(const Duration(milliseconds: 300));
      if (!mounted) return;
      final boundary = _boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (bytes == null) throw Exception("Immagine vuota");
      if (mounted) setState(() => _png = bytes.buffer.asUint8List());
    } catch (e) {
      debugPrint("Immagine da condividere non preparata: $e");
      if (mounted) setState(() => _failed = true);
    }
  }

  XFile get _file => XFile.fromData(_png!, mimeType: "image/png", name: widget.fileName);

  // Nessuna attesa prima di Share: il browser deve sentire che arriva dal tocco
  void _share() {
    Share.shareXFiles([_file], text: widget.shareText).catchError((Object e) {
      debugPrint("Condivisione non riuscita: $e");
      _save();
      return ShareResult.unavailable;
    });
  }

  // Web: scarica il file. App: apre il foglio di sistema, dove c'è "Salva immagine"
  void _save() {
    final Future<void> saving = kIsWeb
        ? _file.saveTo(widget.fileName)
        : Share.shareXFiles([_file]).then((_) {});
    saving.then((_) {
      if (mounted && kIsWeb) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Immagine salvata nei download.")),
        );
      }
    }).catchError((Object e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Immagine non salvata. Riprova.")),
      );
    });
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
              child: _failed
                  ? const Text(
                      "Non sono riuscito a preparare l'immagine. Torna indietro e riprova.",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.error),
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _png == null ? null : _save,
                            icon: const Icon(Icons.download_rounded),
                            label: const Text("Salva"),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: LoadingFilledButton(
                            label: "Condividi",
                            icon: Icons.ios_share_rounded,
                            isLoading: _png == null,
                            onPressed: _share,
                          ),
                        ),
                      ],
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

// Firma in basso: "@utente su TwoSeats"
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
        Text("TwoSeats", style: AppText.display(18).copyWith(color: AppColors.accent)),
      ],
    );
  }
}
