import 'package:flutter/material.dart';
import '../config/moods.dart';
import '../services/movie_service.dart';
import '../services/user_service.dart';
import '../services/watchlist_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/common.dart';
import '../widgets/ui/poster_image.dart';
import '../widgets/ui/poster_tint.dart';
import '../widgets/ui/subscription_picker.dart';
import 'movie_details_screen.dart';

// "Sorprendimi": l'utente dice cosa cerca, l'app pesca un titolo a caso tra quelli adatti
class SurpriseScreen extends StatefulWidget {
  // Scelte già fatte nella schermata "Stasera", da cui si arriva
  final String initialType;
  final String? initialMood;
  final int? initialMaxRuntime;

  const SurpriseScreen({
    super.key,
    this.initialType = "movie",
    this.initialMood,
    this.initialMaxRuntime,
  });

  @override
  State<SurpriseScreen> createState() => _SurpriseScreenState();
}

class _SurpriseScreenState extends State<SurpriseScreen> {
  final MovieService _movieService = MovieService();
  final ScrollController _scroll = ScrollController();

  late String _type = widget.initialType;
  late String? _mood = widget.initialMood;
  late int? _maxRuntime = widget.initialMaxRuntime;
  double? _minRating;
  String? _era;
  bool _mine = true;

  SurprisePick? _pick;
  bool _loading = false;
  String? _error;
  bool _saved = false;

  // Titoli già proposti stasera: "Un altro" non li ripropone
  final Set<String> _shown = {};

  bool get _hasSubscriptions => (UserService.subscriptions.value ?? {}).isNotEmpty;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _roll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final pick = await _movieService.surprise(
        type: _type,
        mood: _mood,
        maxRuntime: _type == "all" ? null : _maxRuntime,
        mine: _mine && _hasSubscriptions,
        minRating: _minRating,
        era: _era,
        exclude: _shown,
      );
      if (!mounted) return;
      _shown.add("${pick.movie.mediaType}:${pick.movie.id}");
      setState(() {
        _pick = pick;
        _saved = false;
        _loading = false;
      });
      _scroll.animateTo(0, duration: AppMotion.of(context, AppMotion.tint), curve: AppMotion.easeOut);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = friendlyError(e);
      });
    }
  }

  // Cambiare una scelta azzera i titoli già proposti: le nuove scelte possono ripescarli
  void _change(VoidCallback change) {
    setState(() {
      change();
      _shown.clear();
    });
  }

  Future<void> _saveToWatchlist() async {
    final movie = _pick!.movie;
    setState(() => _saved = true);
    try {
      await WatchlistService().add(movie.mediaType, movie.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("${movie.title} è nella tua lista Da vedere.")),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saved = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: AnimatedSwitcher(
              duration: AppMotion.of(context, AppMotion.tint),
              switchInCurve: AppMotion.easeOut,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(animation),
                  child: child,
                ),
              ),
              child: _pick == null
                  ? _buildIntro()
                  : _ResultCard(
                      key: ValueKey("${_pick!.movie.mediaType}:${_pick!.movie.id}"),
                      pick: _pick!,
                      saved: _saved,
                      onSave: _saved ? null : _saveToWatchlist,
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error != null) ...[
                  Text(_error!, style: const TextStyle(color: AppColors.error, height: 1.4)),
                  const SizedBox(height: 12),
                ],
                LoadingFilledButton(
                  label: _pick == null ? "Sorprendimi" : "Un altro",
                  icon: Icons.casino_outlined,
                  isLoading: _loading,
                  onPressed: _roll,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 32, 20, 4),
            child: Text("Le tue scelte", style: AppText.display(20)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: "movie", label: Text("Film")),
                    ButtonSegment(value: "tv", label: Text("Serie TV")),
                    ButtonSegment(value: "all", label: Text("Entrambi")),
                  ],
                  selected: {_type},
                  showSelectedIcon: false,
                  onSelectionChanged: (value) => _change(() {
                    _type = value.first;
                    _maxRuntime = null;
                  }),
                )),
          ),
          _label("Che serata è?"),
          _chipRow([
            _chip("Qualsiasi", _mood == null, () => _change(() => _mood = null)),
            for (final m in appMoods)
              _chip(m.label, _mood == m.key, () => _change(() => _mood = m.key), icon: m.icon),
          ]),
          const SizedBox(height: 12),
          _buildServices(),
          _buildMoreFilters(),
        ],
      ),
    );
  }

  int get _extraFilters =>
      (_type != "all" && _maxRuntime != null ? 1 : 0) + (_minRating != null ? 1 : 0) + (_era != null ? 1 : 0);

  // Tempo, gradimento ed epoca: servono di rado, restano chiusi
  Widget _buildMoreFilters() {
    final active = _extraFilters;
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 20),
        childrenPadding: const EdgeInsets.only(bottom: 8),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        iconColor: AppColors.accent,
        collapsedIconColor: AppColors.textMuted,
        title: Text(
          active == 0 ? "Altri filtri" : "Altri filtri · $active attivi",
          style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700),
        ),
        subtitle: const Text(
          "Durata, quanto è piaciuto, di che anni",
          style: TextStyle(color: AppColors.textFaint, fontSize: 13),
        ),
        children: [
          if (_type != "all") ...[
            _label(_type == "tv" ? "Quanto durano gli episodi?" : "Quanto tempo hai?"),
            _chipRow([
              for (final t in _type == "tv" ? episodeTimes : movieTimes)
                _chip(t.label, _maxRuntime == t.minutes, () => _change(() => _maxRuntime = t.minutes)),
            ]),
          ],
          _label("Quanto è piaciuto agli altri?"),
          _chipRow([
            for (final r in ratingOptions)
              _chip(r.label, _minRating == r.min, () => _change(() => _minRating = r.min)),
          ]),
          _label("Di che anni?"),
          _chipRow([
            for (final e in eraOptions) _chip(e.label, _era == e.key, () => _change(() => _era = e.key)),
          ]),
        ],
      ),
    );
  }

  Widget _buildIntro() {
    return Column(
      key: const ValueKey("intro"),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Non sai cosa scegliere?", style: AppText.display(30)),
        const SizedBox(height: 8),
        const Text(
          "Scegli la serata qui sotto, o premi direttamente: peschiamo un titolo adatto che non hai ancora visto.",
          style: TextStyle(color: AppColors.textMuted, fontSize: 16, height: 1.45),
        ),
      ],
    );
  }

  Widget _buildServices() {
    return ValueListenableBuilder<Set<int>?>(
      valueListenable: UserService.subscriptions,
      builder: (context, subs, _) {
        if ((subs ?? {}).isEmpty) {
          return ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
            leading: const Icon(Icons.subscriptions_outlined, color: AppColors.accent),
            title: const Text("A cosa sei abbonato?"),
            subtitle: const Text(
              "Indicalo per pescare solo tra quello che puoi guardare senza pagare altro",
              style: TextStyle(color: AppColors.textFaint),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => showModalBottomSheet<bool>(
              context: context,
              isScrollControlled: true,
              builder: (_) => const SubscriptionsSheet(),
            ),
          );
        }
        return SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          value: _mine,
          onChanged: (value) => _change(() => _mine = value),
          title: const Text("Solo sui miei abbonamenti"),
        );
      },
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
        child: Text(text, style: AppText.display(16)),
      );

  Widget _chipRow(List<Widget> chips) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: chips.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) => chips[i],
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap, {IconData? icon}) {
    return ChoiceChip(
      avatar: icon == null
          ? null
          : Icon(icon, size: 18, color: selected ? AppColors.onAccent : AppColors.textMuted),
      label: Text(label, maxLines: 1),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => onTap(),
      labelStyle: TextStyle(
        color: selected ? AppColors.onAccent : AppColors.textBody,
        fontWeight: FontWeight.w700,
      ),
      side: BorderSide(color: selected ? AppColors.accent : AppColors.line),
    );
  }
}

// Il titolo pescato: locandina, dettagli, dove vederlo, trama
class _ResultCard extends StatelessWidget {
  final SurprisePick pick;
  final bool saved;
  final VoidCallback? onSave;

  const _ResultCard({super.key, required this.pick, required this.saved, required this.onSave});

  @override
  Widget build(BuildContext context) {
    final movie = pick.movie;

    return PosterTintBuilder(
      posterPath: movie.posterPath,
      builder: (context, tint) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.card),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.alphaBlend(
                  (tint ?? AppColors.surface).withOpacity(tint == null ? 1 : 0.3), AppColors.surface),
              AppColors.surface,
            ],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.poster),
                    boxShadow: [
                      BoxShadow(
                        color: (tint ?? Colors.black).withOpacity(0.45),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child:
                      PosterImage(posterPath: movie.posterPath, title: movie.title, width: 120, height: 180),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        [movie.typeLabel, if (movie.year.isNotEmpty) movie.year].join(" · "),
                        style: const TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      Text(movie.title,
                          maxLines: 3, overflow: TextOverflow.ellipsis, style: AppText.display(24)),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final d in pick.details)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: const ShapeDecoration(
                                color: AppColors.surfaceHighest,
                                shape: StadiumBorder(),
                              ),
                              child: Text(d, style: const TextStyle(color: AppColors.textBody, fontSize: 12)),
                            ),
                        ],
                      ),
                      if (pick.service != null) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Icon(
                              pick.onMyServices
                                  ? Icons.check_circle_rounded
                                  : Icons.play_circle_outline_rounded,
                              size: 16,
                              color: pick.onMyServices ? AppColors.accent : AppColors.textMuted,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                pick.onMyServices ? "Incluso in ${pick.service}" : "Su ${pick.service}",
                                style: TextStyle(
                                  color: pick.onMyServices ? AppColors.accent : AppColors.textMuted,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (movie.overview.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                movie.overview,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.textBody, height: 1.5),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onSave,
                    icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_add_outlined, size: 18),
                    label: Text(saved ? "In lista" : "Da vedere", maxLines: 1),
                  ),
                ),
                const SizedBox(width: 10),
                // Pulsanti secondari: il principale resta "Un altro", sotto la card
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => MovieDetailsScreen(movie: movie)),
                    ),
                    icon: const Icon(Icons.info_outline_rounded, size: 18),
                    label: const Text("Dettagli", maxLines: 1),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
