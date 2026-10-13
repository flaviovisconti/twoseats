import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../config/moods.dart';
import '../services/match_service.dart';
import '../models/watch_providers.dart';
import '../services/user_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/auth_layout.dart';
import '../widgets/ui/common.dart';
import '../widgets/ui/match_icon.dart';
import '../widgets/ui/pressable.dart';
import '../widgets/ui/subscription_picker.dart';
import 'match_lobby_screen.dart';

class MatchScreen extends StatefulWidget {
  const MatchScreen({super.key});

  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends State<MatchScreen> {
  final TextEditingController _roomCodeController = TextEditingController();
  final MatchService _matchService = MatchService();

  bool _isCreating = false;
  bool _isJoining = false;
  // false = organizzo io, true = ho ricevuto un codice
  bool _joinMode = false;
  String? _errorMessage;

  // Impostazioni della serata
  String _mediaType = "movie";
  String _source = "popular";
  int? _genreId;
  int? _providerId;
  String? _mood;
  int? _maxRuntime;
  bool _ourServices = false;
  final Map<String, Future<MatchOptions>> _options = {};

  Future<MatchOptions> _optionsFor(String type) =>
      _options.putIfAbsent(type, () => _matchService.getOptions(type));

  Future<void> _createRoom() async {
    setState(() {
      _isCreating = true;
      _errorMessage = null;
    });

    try {
      final popular = _source == "popular";
      final room = await _matchService.createRoom(
        mediaType: _mediaType,
        source: _source,
        genreId: popular ? _genreId : null,
        providerId: popular && !_ourServices ? _providerId : null,
        mood: popular && _genreId == null ? _mood : null,
        maxRuntime: _maxRuntime,
        ourServices: popular && _ourServices,
      );
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => MatchLobbyScreen(roomCode: room.roomCode, initialRoom: room),
        ),
      );
    } catch (e) {
      setState(() {
        _errorMessage = friendlyError(e);
      });
    } finally {
      if (mounted) {
        setState(() {
          _isCreating = false;
        });
      }
    }
  }

  Future<void> _joinRoom() async {
    final roomCode = _roomCodeController.text.trim();
    if (roomCode.isEmpty) return;

    setState(() {
      _isJoining = true;
      _errorMessage = null;
    });

    try {
      await openRoom(context, roomCode);
    } finally {
      if (mounted) {
        setState(() {
          _isJoining = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _roomCodeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text("Serata cinema", style: AppText.display(36)),
              const SizedBox(height: 10),
              const Text(
                "Da 2 a 8 persone scorrono gli stessi titoli: vince quello che piace a tutti.",
                style: TextStyle(color: AppColors.textMuted, fontSize: 16, height: 1.45),
              ),
              const SizedBox(height: 24),
              // Prima domanda: organizzi tu o ti hanno mandato un codice?
              Row(
                children: [
                  Expanded(
                    child: _ModeTile(
                      selected: !_joinMode,
                      icon: const MatchIcon(filled: true),
                      title: "Crea una stanza",
                      subtitle: "Organizzi tu",
                      onTap: () => setState(() => _joinMode = false),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ModeTile(
                      selected: _joinMode,
                      icon: const Icon(Icons.dialpad_rounded),
                      title: "Ho un codice",
                      subtitle: "Entra da ospite",
                      onTap: () => setState(() => _joinMode = true),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              AnimatedSwitcher(
                duration: AppMotion.of(context, AppMotion.fast),
                switchInCurve: AppMotion.easeOut,
                child: _joinMode ? _buildJoin() : _buildCreate(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Ospite: solo il codice ricevuto
  Widget _buildJoin() {
    final canJoin = _roomCodeController.text.length == 6;
    return Column(
      key: const ValueKey("join"),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _roomCodeController,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.go,
          maxLength: 6,
          autofocus: true,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) {
            if (canJoin) _joinRoom();
          },
          style: AppText.display(28).copyWith(fontFeatures: AppText.tabular, letterSpacing: 8),
          decoration: const InputDecoration(
            labelText: "Codice della stanza",
            hintText: "000000",
            helperText: "Le 6 cifre che ti hanno mandato",
            counterText: "",
          ),
        ),
        const SizedBox(height: 20),
        if (_errorMessage != null) FormErrorText(_errorMessage!),
        LoadingFilledButton(
          label: "Entra nella stanza",
          isLoading: _isJoining,
          onPressed: canJoin ? _joinRoom : null,
        ),
      ],
    );
  }

  // Chi organizza: cosa guardate e che serata è; il resto in "Altri filtri"
  Widget _buildCreate() {
    final popular = _source == "popular";
    return Column(
      key: const ValueKey("create"),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label("Cosa guardate?"),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: "movie", label: Text("Film")),
            ButtonSegment(value: "tv", label: Text("Serie TV")),
          ],
          selected: {_mediaType},
          showSelectedIcon: false,
          onSelectionChanged: (value) => setState(() {
            _mediaType = value.first;
            // Generi, piattaforme e durate cambiano tra film e serie
            _genreId = null;
            _providerId = null;
            _maxRuntime = null;
          }),
        ),
        const SizedBox(height: 24),
        if (popular) ...[
          _label("Che serata è?"),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _choice("Qualsiasi", _mood == null && _genreId == null,
                  () => setState(() {
                        _mood = null;
                        _genreId = null;
                      })),
              for (final m in appMoods)
                _choice(m.label, _mood == m.key && _genreId == null,
                    () => setState(() {
                          _mood = m.key;
                          _genreId = null;
                        }),
                    icon: m.icon),
            ],
          ),
          const SizedBox(height: 20),
          _buildOurServices(),
        ] else
          const Text(
            "Pescheremo dai titoli che avete salvato in \"Da vedere\": prima quelli che compaiono in più liste.",
            style: TextStyle(color: AppColors.textMuted, height: 1.45),
          ),
        const SizedBox(height: 8),
        _buildMoreFilters(),
        const SizedBox(height: 24),
        if (_errorMessage != null) FormErrorText(_errorMessage!),
        LoadingFilledButton(
          label: "Crea la stanza",
          isLoading: _isCreating,
          onPressed: _createRoom,
        ),
      ],
    );
  }

  int get _extraFilters =>
      (_source != "popular" ? 1 : 0) +
      (_maxRuntime != null ? 1 : 0) +
      (_genreId != null ? 1 : 0) +
      (_providerId != null ? 1 : 0);

  // Fonte dei titoli, durata, genere preciso e piattaforma: servono di rado, restano chiusi
  Widget _buildMoreFilters() {
    final popular = _source == "popular";
    final active = _extraFilters;
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 8),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        iconColor: AppColors.accent,
        collapsedIconColor: AppColors.textMuted,
        title: Text(
          active == 0 ? "Altri filtri" : "Altri filtri · $active attivi",
          style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700),
        ),
        subtitle: const Text(
          "Da dove pescare, durata, genere, piattaforma",
          style: TextStyle(color: AppColors.textFaint, fontSize: 13),
        ),
        children: [
          _label("Da dove pescare i titoli"),
          _SourceOption(
            selected: popular,
            icon: Icons.local_fire_department_outlined,
            title: "I più popolari",
            subtitle: "Scelti in base alla serata che volete",
            onTap: () => setState(() => _source = "popular"),
          ),
          const SizedBox(height: 10),
          _SourceOption(
            selected: !popular,
            icon: Icons.bookmarks_outlined,
            title: "Le vostre liste Da vedere",
            subtitle: "Prima i titoli che compaiono in più liste",
            onTap: () => setState(() => _source = "watchlists"),
          ),
          const SizedBox(height: 20),
          _label(_mediaType == "tv" ? "Quanto durano gli episodi?" : "Quanto tempo avete?"),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in _mediaType == "tv" ? episodeTimes : movieTimes)
                _choice(t.label, _maxRuntime == t.minutes, () => setState(() => _maxRuntime = t.minutes)),
            ],
          ),
          if (popular)
            FutureBuilder<MatchOptions>(
              future: _optionsFor(_mediaType),
              builder: (context, snapshot) {
                final options = snapshot.data;
                if (options == null) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 20),
                    child: snapshot.hasError
                        ? const Text(
                            "Generi e piattaforme non disponibili: la stanza userà i più popolari.",
                            style: TextStyle(color: AppColors.textFaint),
                          )
                        : const LinearProgressIndicator(minHeight: 2),
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 20),
                    _label("Un genere preciso"),
                    const Padding(
                      padding: EdgeInsets.only(bottom: 10),
                      child: Text(
                        "Prende il posto della serata scelta sopra.",
                        style: TextStyle(color: AppColors.textFaint, fontSize: 13),
                      ),
                    ),
                    _chipRow([
                      _choice("Nessuno", _genreId == null, () => setState(() => _genreId = null)),
                      for (final g in options.genres)
                        _choice(g.name, _genreId == g.id, () => setState(() {
                              _genreId = g.id;
                              _mood = null;
                            })),
                    ]),
                    if (!_ourServices) ...[
                      const SizedBox(height: 20),
                      _label("Piattaforma"),
                      _chipRow([
                        _choice("Tutte", _providerId == null, () => setState(() => _providerId = null)),
                        for (final p in options.providers) _providerChip(p),
                      ]),
                    ],
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text, style: AppText.display(17)),
      );

  // Solo titoli sugli abbonamenti di chi è nella stanza
  Widget _buildOurServices() {
    return ValueListenableBuilder<Set<int>?>(
      valueListenable: UserService.subscriptions,
      builder: (context, subs, _) {
        return Material(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: SwitchListTile(
            value: _ourServices,
            onChanged: (value) async {
              if (value && (subs ?? {}).isEmpty) {
                final saved = await showModalBottomSheet<bool>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => const SubscriptionsSheet(),
                );
                if (saved != true) return;
              }
              setState(() {
                _ourServices = value;
                if (value) _providerId = null;
              });
            },
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card)),
            title: const Text("Sui vostri abbonamenti"),
            subtitle: const Text(
              "Le piattaforme che avete tutti; se non ce ne sono in comune, quelle di almeno uno di voi",
              style: TextStyle(color: AppColors.textFaint, fontSize: 13),
            ),
          ),
        );
      },
    );
  }

  Widget _chipRow(List<Widget> chips) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: chips.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) => chips[i],
      ),
    );
  }

  Widget _choice(String label, bool selected, VoidCallback onTap, {IconData? icon}) {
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

  Widget _providerChip(StreamingProvider p) {
    final selected = _providerId == p.id;
    return ChoiceChip(
      avatar: p.logoPath == null
          ? null
          : ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Image.network("https://image.tmdb.org/t/p/w45${p.logoPath}"),
            ),
      label: Text(p.name),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => setState(() => _providerId = p.id),
      labelStyle: TextStyle(
        color: selected ? AppColors.onAccent : AppColors.textBody,
        fontWeight: FontWeight.w700,
      ),
      side: BorderSide(color: selected ? AppColors.accent : AppColors.line),
    );
  }
}

// Una delle due strade del Match: organizzare o entrare con un codice
class _ModeTile extends StatelessWidget {
  final bool selected;
  final Widget icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ModeTile({
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.of(context, AppMotion.fast),
          curve: AppMotion.easeOut,
          padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
          decoration: BoxDecoration(
            color: selected ? AppColors.accent : AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: selected ? AppColors.accent : AppColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconTheme(
                data: IconThemeData(color: selected ? AppColors.onAccent : AppColors.accent, size: 28),
                child: icon,
              ),
              const SizedBox(height: 14),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.display(17).copyWith(
                  color: selected ? AppColors.onAccent : AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? AppColors.onAccent.withOpacity(0.8) : AppColors.textMuted,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Una delle due fonti dei titoli, selezionabile come un'opzione radio
class _SourceOption extends StatelessWidget {
  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SourceOption({
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: AnimatedContainer(
          duration: AppMotion.of(context, AppMotion.fast),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected ? AppColors.accent.withOpacity(0.12) : AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(
              color: selected ? AppColors.accent : AppColors.line,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: selected ? AppColors.accent : AppColors.textMuted),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            color: AppColors.textPrimary, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                color: selected ? AppColors.accent : AppColors.textFaint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
