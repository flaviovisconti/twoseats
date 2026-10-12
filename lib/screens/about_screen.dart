import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/api_config.dart';
import '../theme/app_theme.dart';

// Informazioni sull'app e attribuzione delle fonti dei dati (obbligatoria per TMDB e JustWatch)
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const String version = "1.0.0";

  void _open(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Informazioni")),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Text("Cinemapp", style: AppText.display(36)),
          const Text("Versione $version", style: TextStyle(color: AppColors.textFaint)),
          const SizedBox(height: 12),
          const Text(
            "Il diario dei tuoi film e delle tue serie, e le serate da scegliere insieme.",
            style: TextStyle(color: AppColors.textMuted, fontSize: 16, height: 1.45),
          ),
          const SizedBox(height: 32),
          Text("Fonti dei dati", style: AppText.display(20)),
          const SizedBox(height: 16),
          _Source(
            badge: const _TmdbBadge(),
            text: "Questo prodotto usa le API di TMDB ma non è approvato né certificato da TMDB. "
                "Titoli, trame, locandine e generi arrivano da The Movie Database.",
            linkLabel: "themoviedb.org",
            onTap: () => _open("https://www.themoviedb.org"),
          ),
          const SizedBox(height: 20),
          _Source(
            badge: const _TextBadge("JustWatch"),
            text: "Le informazioni su dove vedere film e serie in Italia (abbonamento, noleggio, acquisto) "
                "sono fornite da JustWatch.",
            linkLabel: "justwatch.com",
            onTap: () => _open("https://www.justwatch.com/it"),
          ),
          const SizedBox(height: 32),
          Text("Privacy", style: AppText.display(20)),
          const SizedBox(height: 8),
          const Text(
            "Puoi scaricare i tuoi dati o cancellare l'account dalle Impostazioni.",
            style: TextStyle(color: AppColors.textMuted, height: 1.45),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _open("${ApiConfig.webAppUrl}/privacy.html"),
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: const Text("Informativa sulla privacy"),
            ),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => showLicensePage(
                context: context,
                applicationName: "Cinemapp",
                applicationVersion: version,
              ),
              child: const Text("Licenze del software e dei caratteri"),
            ),
          ),
        ],
      ),
    );
  }
}

class _Source extends StatelessWidget {
  final Widget badge;
  final String text;
  final String linkLabel;
  final VoidCallback onTap;

  const _Source({required this.badge, required this.text, required this.linkLabel, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        badge,
        const SizedBox(height: 10),
        Text(text, style: const TextStyle(color: AppColors.textBody, height: 1.5)),
        TextButton.icon(
          onPressed: onTap,
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
          icon: const Icon(Icons.open_in_new_rounded, size: 16),
          label: Text(linkLabel),
        ),
      ],
    );
  }
}

// Marchio di TMDB nei suoi colori. Prima di pubblicare va sostituito con il logo ufficiale
// (themoviedb.org/about/logos-attribution), da aggiungere negli asset
class _TmdbBadge extends StatelessWidget {
  const _TmdbBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        gradient: const LinearGradient(colors: [Color(0xFF90CEA1), Color(0xFF01B4E4)]),
      ),
      child: const Text(
        "TMDB",
        style: TextStyle(color: Color(0xFF0D253F), fontWeight: FontWeight.w800, fontSize: 18, letterSpacing: 1),
      ),
    );
  }
}

class _TextBadge extends StatelessWidget {
  final String label;

  const _TextBadge(this.label);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceHigh,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.line),
      ),
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
    );
  }
}
