import 'package:flutter/material.dart';
import '../services/series_service.dart';
import '../theme/app_theme.dart';
import 'ui/common.dart';

// Nella scheda di una serie: fin dove sei arrivato e il prossimo episodio da vedere
class SeriesProgressCard extends StatefulWidget {
  final String tmdbId;

  const SeriesProgressCard({super.key, required this.tmdbId});

  @override
  State<SeriesProgressCard> createState() => _SeriesProgressCardState();
}

class _SeriesProgressCardState extends State<SeriesProgressCard> {
  final SeriesService _service = SeriesService();
  SeriesProgress? _progress;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _service.get(widget.tmdbId).then((p) {
      if (mounted) setState(() => _progress = p);
    }).catchError((_) {
      // Senza dati la sezione resta nascosta
    });
  }

  Future<void> _save(int season, int episode) async {
    setState(() => _busy = true);
    try {
      final p = await _service.save(widget.tmdbId, season, episode);
      if (mounted) setState(() => _progress = p);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    setState(() => _busy = true);
    try {
      await _service.reset(widget.tmdbId);
      final p = await _service.get(widget.tmdbId);
      if (mounted) setState(() => _progress = p);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _choose() async {
    final progress = _progress!;
    final choice = await showModalBottomSheet<(int, int)?>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _EpisodePicker(progress: progress),
    );
    if (choice == null) return;
    if (choice.$1 == 0) {
      await _reset();
    } else {
      await _save(choice.$1, choice.$2);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _progress;
    if (p == null || p.seasons.isEmpty) return const SizedBox.shrink();

    final String status;
    if (!p.started) {
      status = "Segna l'ultimo episodio che hai visto: ti ricordiamo il prossimo e ti avvisiamo delle nuove stagioni.";
    } else if (p.caughtUp) {
      status = "Sei in pari: hai visto S${p.lastSeason} · E${p.lastEpisode}. Ti avvisiamo quando esce una nuova stagione.";
    } else {
      status = "Hai visto fino a S${p.lastSeason} · E${p.lastEpisode}.";
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Il tuo avanzamento", style: AppText.display(18)),
          const SizedBox(height: 8),
          Text(status, style: const TextStyle(color: AppColors.textMuted, height: 1.45)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (p.started && !p.caughtUp)
                FilledButton.icon(
                  onPressed: _busy ? null : () => _save(p.nextSeason!, p.nextEpisode!),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: Text("Visto S${p.nextSeason} · E${p.nextEpisode}"),
                ),
              OutlinedButton.icon(
                onPressed: _busy ? null : _choose,
                icon: const Icon(Icons.format_list_numbered_rounded, size: 18),
                label: Text(p.started ? "Cambia" : "Segna dove sei"),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// Scelta di stagione ed episodio. Restituisce (stagione, episodio), oppure (0, 0) per togliere l'avanzamento
class _EpisodePicker extends StatefulWidget {
  final SeriesProgress progress;

  const _EpisodePicker({required this.progress});

  @override
  State<_EpisodePicker> createState() => _EpisodePickerState();
}

class _EpisodePickerState extends State<_EpisodePicker> {
  late int _season = widget.progress.lastSeason ?? widget.progress.seasons.first.number;

  @override
  Widget build(BuildContext context) {
    final seasons = widget.progress.seasons;
    final current = seasons.firstWhere((s) => s.number == _season, orElse: () => seasons.first);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text("Fin dove sei arrivato?", style: AppText.display(24)),
              const SizedBox(height: 6),
              const Text("Tocca l'ultimo episodio che hai visto.", style: TextStyle(color: AppColors.textMuted)),
              const SizedBox(height: 16),
              SizedBox(
                height: 44,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: seasons.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final s = seasons[i];
                    final selected = s.number == _season;
                    return ChoiceChip(
                      label: Text("Stagione ${s.number}"),
                      selected: selected,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _season = s.number),
                      labelStyle: TextStyle(
                        color: selected ? AppColors.onAccent : AppColors.textBody,
                        fontWeight: FontWeight.w700,
                      ),
                      side: BorderSide(color: selected ? AppColors.accent : AppColors.line),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var e = 1; e <= current.episodes; e++) _episodeButton(current.number, e),
                ],
              ),
              if (widget.progress.started) ...[
                const SizedBox(height: 20),
                TextButton(
                  onPressed: () => Navigator.pop(context, (0, 0)),
                  child: const Text("Togli l'avanzamento", style: TextStyle(color: AppColors.error)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _episodeButton(int season, int episode) {
    final p = widget.progress;
    // Già visti: fino all'ultimo episodio segnato
    final seen = p.started &&
        (season < p.lastSeason! || (season == p.lastSeason && episode <= p.lastEpisode!));
    return SizedBox(
      width: 52,
      height: 44,
      child: seen
          ? FilledButton(
              onPressed: () => Navigator.pop(context, (season, episode)),
              style: FilledButton.styleFrom(padding: EdgeInsets.zero),
              child: Text("$episode", style: const TextStyle(fontFeatures: AppText.tabular)),
            )
          : OutlinedButton(
              onPressed: () => Navigator.pop(context, (season, episode)),
              style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
              child: Text("$episode", style: const TextStyle(fontFeatures: AppText.tabular)),
            ),
    );
  }
}
