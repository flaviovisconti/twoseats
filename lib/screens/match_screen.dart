import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../config/moods.dart';
import '../services/match_service.dart';
import '../models/watch_providers.dart';
import '../services/user_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/auth_layout.dart';
import '../widgets/ui/common.dart';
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
    final canJoin = _roomCodeController.text.length == 6;

    return Scaffold(
      appBar: AppBar(title: const Text("Match")),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text("Serata cinema", style: AppText.display(36)),
              const SizedBox(height: 10),
              const Text(
                "Da 2 a 8 persone: scorrete gli stessi dieci titoli e alla fine vedete quelli che piacciono a tutti, e quelli che piacciono alla maggioranza.",
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 16,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 32),
              _buildSetup(),
              const SizedBox(height: 24),
              if (_errorMessage != null) FormErrorText(_errorMessage!),
              LoadingFilledButton(
                label: "Crea una stanza",
                icon: Icons.add_rounded,
                isLoading: _isCreating,
                onPressed: _createRoom,
              ),
              const SizedBox(height: 32),
              const Row(
                children: [
                  Expanded(child: Divider()),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      "oppure entra con un codice",
                      style: TextStyle(color: AppColors.textFaint, fontSize: 13),
                    ),
                  ),
                  Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: 28),
              TextField(
                controller: _roomCodeController,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.go,
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) {
                  if (canJoin) _joinRoom();
                },
                style: AppText.display(26).copyWith(
                  fontFeatures: AppText.tabular,
                  letterSpacing: 6,
                ),
                decoration: const InputDecoration(
                  labelText: "Codice della stanza",
                  hintText: "000000",
                  counterText: "",
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 52,
                child: OutlinedButton(
                  onPressed: _isJoining || !canJoin ? null : _joinRoom,
                  child: _isJoining
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.2),
                        )
                      : const Text("Entra nella stanza"),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text, style: AppText.display(17)),
      );

  // Scelte della serata: cosa guardare, da dove pescare i titoli, filtri
  Widget _buildSetup() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label("Cosa guardate"),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: "movie", label: Text("Film"), icon: Icon(Icons.local_movies_outlined)),
            ButtonSegment(value: "tv", label: Text("Serie TV"), icon: Icon(Icons.live_tv_rounded)),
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
          style: SegmentedButton.styleFrom(
            selectedBackgroundColor: AppColors.accent,
            selectedForegroundColor: AppColors.onAccent,
            side: const BorderSide(color: AppColors.line),
          ),
        ),
        const SizedBox(height: 24),
        _label("Da dove pescare i titoli"),
        _SourceOption(
          selected: _source == "popular",
          icon: Icons.local_fire_department_outlined,
          title: "I più popolari",
          subtitle: "Puoi filtrare per genere e piattaforma",
          onTap: () => setState(() => _source = "popular"),
        ),
        const SizedBox(height: 10),
        _SourceOption(
          selected: _source == "watchlists",
          icon: Icons.bookmarks_outlined,
          title: "Le vostre liste Da vedere",
          subtitle: "Prima i titoli che compaiono in più liste",
          onTap: () => setState(() => _source = "watchlists"),
        ),
        const SizedBox(height: 24),
        _label(_mediaType == "tv" ? "Quanto durano gli episodi?" : "Quanto tempo avete?"),
        _chipRow([
          for (final t in _mediaType == "tv" ? episodeTimes : movieTimes)
            _choice(t.label, _maxRuntime == t.minutes, () => setState(() => _maxRuntime = t.minutes)),
        ]),
        if (_source == "popular") ...[
          const SizedBox(height: 24),
          _label("Che serata è?"),
          _chipRow([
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
                      })),
          ]),
          const SizedBox(height: 16),
          _buildOurServices(),
          const SizedBox(height: 20),
          FutureBuilder<MatchOptions>(
            future: _optionsFor(_mediaType),
            builder: (context, snapshot) {
              final options = snapshot.data;
              if (options == null) {
                return snapshot.hasError
                    ? const Text(
                        "Generi e piattaforme non disponibili: la stanza userà i più popolari.",
                        style: TextStyle(color: AppColors.textFaint),
                      )
                    : const LinearProgressIndicator(minHeight: 2);
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label("Oppure un genere preciso"),
                  _chipRow([
                    _choice("Qualsiasi", _genreId == null, () => setState(() => _genreId = null)),
                    for (final g in options.genres)
                      _choice(g.name, _genreId == g.id, () => setState(() => _genreId = g.id)),
                  ]),
                  if (!_ourServices) ...[
                    const SizedBox(height: 20),
                    _label("Piattaforma"),
                    _chipRow([
                      _choice("Tutte", _providerId == null, () => setState(() => _providerId = null)),
                      for (final p in options.providers)
                        _providerChip(p),
                    ]),
                  ],
                ],
              );
            },
          ),
        ],
      ],
    );
  }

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

  Widget _choice(String label, bool selected, VoidCallback onTap) {
    return ChoiceChip(
      label: Text(label),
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
