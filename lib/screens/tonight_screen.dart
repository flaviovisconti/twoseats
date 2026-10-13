import 'package:flutter/material.dart';
import '../config/moods.dart';
import '../models/movie.dart';
import '../services/movie_service.dart';
import '../services/user_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/common.dart';
import '../widgets/ui/match_icon.dart';
import '../widgets/ui/poster_tile.dart';
import '../widgets/ui/skeleton.dart';
import '../widgets/ui/pressable.dart';
import '../widgets/ui/subscription_picker.dart';
import 'main_screen.dart';
import 'surprise_screen.dart';

// "Cosa guardo stasera?": umore, tempo a disposizione e abbonamenti, poi una griglia di titoli
class TonightScreen extends StatefulWidget {
  const TonightScreen({super.key});

  @override
  State<TonightScreen> createState() => _TonightScreenState();
}

class _TonightScreenState extends State<TonightScreen> {
  final MovieService _movieService = MovieService();

  String _type = "movie";
  String? _mood;
  int? _maxRuntime;
  bool _mine = true;

  final List<Movie> _items = [];
  int _page = 1;
  bool _hasMore = false;
  bool _loading = false;
  String? _error;

  // Ogni nuova ricerca annulla le risposte di quelle precedenti
  int _requestId = 0;

  bool get _hasSubscriptions => (UserService.subscriptions.value ?? {}).isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (UserService.subscriptions.value == null) {
      UserService.loadSubscriptions().then((_) {
        if (mounted) _search();
      });
    } else {
      _search();
    }
  }

  Future<void> _search({bool more = false}) async {
    final id = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
      if (!more) {
        _items.clear();
        _page = 1;
      }
    });
    try {
      final result = await _movieService.tonight(
        type: _type,
        mood: _mood,
        maxRuntime: _maxRuntime,
        mine: _mine && _hasSubscriptions,
        page: more ? _page + 1 : 1,
      );
      if (!mounted || id != _requestId) return;
      setState(() {
        if (more) _page++;
        final known = _items.map((m) => "${m.mediaType}:${m.id}").toSet();
        _items.addAll(result.items.where((m) => !known.contains("${m.mediaType}:${m.id}")));
        _hasMore = result.hasMore;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || id != _requestId) return;
      setState(() {
        _loading = false;
        _error = friendlyError(e);
      });
    }
  }

  void _update(VoidCallback change) {
    setState(change);
    _search();
  }

  Future<void> _chooseSubscriptions() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const SubscriptionsSheet(),
    );
    if (saved == true && mounted) _update(() => _mine = true);
  }

  @override
  Widget build(BuildContext context) {
    final times = _type == "tv" ? episodeTimes : movieTimes;

    return Scaffold(
      appBar: AppBar(),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Cosa guardo stasera?", style: AppText.display(30)),
                  const SizedBox(height: 16),
                  // Due scorciatoie: decide l'app, oppure si sceglie insieme con il Match
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: _buildSurpriseEntry()),
                        const SizedBox(width: 12),
                        Expanded(child: _buildMatchEntry()),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child:   SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: "movie", label: Text("Film")),
                        ButtonSegment(value: "tv", label: Text("Serie TV")),
                        ButtonSegment(value: "all", label: Text("Entrambi")),
                      ],
                      selected: {_type},
                      showSelectedIcon: false,
                      onSelectionChanged: (value) => _update(() {
                        _type = value.first;
                        // Le durate dei film e degli episodi sono diverse
                        _maxRuntime = null;
                      }),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(child: _label("Che serata è?")),
          SliverToBoxAdapter(
            child: _chipRow([
              _chip("Qualsiasi", _mood == null, () => _update(() => _mood = null)),
              for (final m in appMoods)
                _chip(m.label, _mood == m.key, () => _update(() => _mood = m.key), icon: m.icon),
            ]),
          ),
          if (_type != "all") ...[
            SliverToBoxAdapter(child: _label("Quanto tempo hai?")),
            SliverToBoxAdapter(
              child: _chipRow([
                for (final t in times)
                  _chip(t.label, _maxRuntime == t.minutes, () => _update(() => _maxRuntime = t.minutes)),
              ]),
            ),
          ],
          SliverToBoxAdapter(child: _buildServicesToggle()),
          ..._buildResults(),
        ],
      ),
    );
  }

  // "Non sai decidere?": porta a Sorprendimi con le scelte già fatte qui
  Widget _buildSurpriseEntry() {
    return _ShortcutCard(
      icon: const Icon(Icons.casino_outlined),
      title: "Sorprendimi",
      subtitle: "Un titolo a caso, scelto per te",
      highlighted: true,
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => SurpriseScreen(
            initialType: _type,
            initialMood: _mood,
            initialMaxRuntime: _maxRuntime,
          ),
        ),
      ),
    );
  }

  // Si guarda in compagnia: la scheda Match
  Widget _buildMatchEntry() {
    return _ShortcutCard(
      icon: const MatchIcon(filled: true),
      title: "Scegliete in due",
      subtitle: "Votate insieme con il Match",
      onTap: () => MainScreen.openTab(context, MainScreen.matchTab),
    );
  }

  Widget _buildServicesToggle() {
    return ValueListenableBuilder<Set<int>?>(
      valueListenable: UserService.subscriptions,
      builder: (context, subs, _) {
        final has = (subs ?? {}).isNotEmpty;
        return Padding(
          padding: const EdgeInsets.fromLTRB(8, 12, 12, 4),
          child: has
              ? SwitchListTile(
                  value: _mine,
                  onChanged: (value) => _update(() => _mine = value),
                  title: const Text("Solo sui miei abbonamenti"),
                  subtitle: const Text(
                    "Niente noleggi o acquisti",
                    style: TextStyle(color: AppColors.textFaint),
                  ),
                )
              : ListTile(
                  leading: const Icon(Icons.subscriptions_outlined, color: AppColors.accent),
                  title: const Text("A cosa sei abbonato?"),
                  subtitle: const Text(
                    "Indicalo per vedere solo quello che puoi guardare senza pagare altro",
                    style: TextStyle(color: AppColors.textFaint),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _chooseSubscriptions,
                ),
        );
      },
    );
  }

  List<Widget> _buildResults() {
    if (_error != null && _items.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: MessageState(
            icon: Icons.cloud_off_rounded,
            title: "Titoli non disponibili",
            message: _error,
            actionLabel: "Riprova",
            onAction: _search,
            isError: true,
          ),
        ),
      ];
    }
    if (_loading && _items.isEmpty) {
      return [
        SliverPadding(
          padding: const EdgeInsets.all(20),
          sliver: SliverGrid(
            gridDelegate: _grid,
            delegate: SliverChildBuilderDelegate(
              (_, __) => const Skeleton(height: double.infinity, radius: AppRadius.poster),
              childCount: 6,
            ),
          ),
        ),
      ];
    }
    if (_items.isEmpty) {
      return const [
        SliverToBoxAdapter(
          child: MessageState(
            icon: Icons.movie_filter_outlined,
            title: "Nessun titolo",
            message: "Con questi filtri non c'è niente che non hai già visto. Prova ad allargarli.",
          ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
        sliver: SliverGrid(
          gridDelegate: _grid,
          delegate: SliverChildBuilderDelegate(
            (context, index) => LayoutBuilder(
              builder: (context, constraints) => PosterTile(
                movie: _items[index],
                width: constraints.maxWidth,
                height: constraints.maxWidth * 1.5,
                showType: _type == "all",
              ),
            ),
            childCount: _items.length,
          ),
        ),
      ),
      if (_hasMore)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            child: OutlinedButton(
              onPressed: _loading ? null : () => _search(more: true),
              child: _loading
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2))
                  : const Text("Altri titoli"),
            ),
          ),
        )
      else
        const SliverToBoxAdapter(child: SizedBox(height: 32)),
    ];
  }

  static const _grid = SliverGridDelegateWithMaxCrossAxisExtent(
    maxCrossAxisExtent: 140,
    crossAxisSpacing: 12,
    mainAxisSpacing: 16,
    childAspectRatio: 0.52,
  );

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 10),
        child: Text(text, style: AppText.display(17)),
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

// Scorciatoia compatta in cima a Stasera
class _ShortcutCard extends StatelessWidget {
  final Widget icon;
  final String title;
  final String subtitle;
  final bool highlighted;
  final VoidCallback onTap;

  const _ShortcutCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: highlighted ? AppColors.accent.withOpacity(0.14) : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: highlighted ? AppColors.accent.withOpacity(0.5) : AppColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconTheme(data: const IconThemeData(color: AppColors.accent, size: 24), child: icon),
            const SizedBox(height: 10),
            Text(title, style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(subtitle, style: const TextStyle(color: AppColors.textMuted, fontSize: 13, height: 1.3)),
          ],
        ),
      ),
    );
  }
}
