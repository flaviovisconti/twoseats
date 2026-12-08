import 'package:flutter/material.dart';
import '../../models/watch_providers.dart';
import '../../services/user_service.dart';
import '../../theme/app_theme.dart';
import 'common.dart';
import 'pressable.dart';

// Griglia di piattaforme da toccare per indicare a quali si è abbonati
class SubscriptionPicker extends StatefulWidget {
  final Set<int> selected;
  final ValueChanged<Set<int>> onChanged;

  const SubscriptionPicker({super.key, required this.selected, required this.onChanged});

  @override
  State<SubscriptionPicker> createState() => _SubscriptionPickerState();
}

// Le piattaforme più diffuse in Italia, in quest'ordine; le altre stanno in "Altre piattaforme"
const List<String> _italianOrder = [
  "netflix",
  "amazon prime video",
  "disney",
  "now",
  "sky",
  "rai",
  "infinity",
  "apple tv",
  "paramount",
  "timvision",
  "discovery",
  "crunchyroll",
];

int _rank(StreamingProvider p) {
  final name = p.name.toLowerCase();
  for (var i = 0; i < _italianOrder.length; i++) {
    final key = _italianOrder[i];
    if (key == "now" ? name == "now" || name.startsWith("now ") : name.contains(key)) return i;
  }
  return -1;
}

class _SubscriptionPickerState extends State<SubscriptionPicker> {
  late Future<List<StreamingProvider>> _providers = UserService().getProviders();
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<StreamingProvider>>(
      future: _providers,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return MessageState(
            icon: Icons.cloud_off_rounded,
            title: "Piattaforme non disponibili",
            message: friendlyError(snapshot.error!),
            actionLabel: "Riprova",
            onAction: () => setState(() => _providers = UserService().getProviders()),
            isError: true,
          );
        }
        final providers = snapshot.data;
        if (providers == null) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final main = providers.where((p) => _rank(p) >= 0).toList()
          ..sort((a, b) => _rank(a).compareTo(_rank(b)));
        final others = providers.where((p) => _rank(p) < 0).toList();
        // Se tra le "altre" ce n'è già una scelta, le mostro tutte
        final showOthers = _showAll || others.any((p) => widget.selected.contains(p.id));

        Widget grid(List<StreamingProvider> list) => Wrap(
              spacing: 10,
              runSpacing: 14,
              children: [
                for (final p in list)
                  _ProviderTile(
                    provider: p,
                    selected: widget.selected.contains(p.id),
                    onTap: () {
                      final next = Set<int>.from(widget.selected);
                      next.contains(p.id) ? next.remove(p.id) : next.add(p.id);
                      widget.onChanged(next);
                    },
                  ),
              ],
            );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            grid(main.isEmpty ? providers : main),
            if (main.isNotEmpty && others.isNotEmpty) ...[
              const SizedBox(height: 12),
              if (showOthers) ...[
                const SizedBox(height: 8),
                Text("Altre piattaforme", style: AppText.display(15).copyWith(color: AppColors.textMuted)),
                const SizedBox(height: 12),
                grid(others),
              ] else
                TextButton.icon(
                  onPressed: () => setState(() => _showAll = true),
                  icon: const Icon(Icons.expand_more_rounded),
                  label: Text("Altre piattaforme (${others.length})"),
                ),
            ],
          ],
        );
      },
    );
  }
}

class _ProviderTile extends StatelessWidget {
  final StreamingProvider provider;
  final bool selected;
  final VoidCallback onTap;

  const _ProviderTile({required this.provider, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: provider.name,
      child: Pressable(
        onTap: onTap,
        child: SizedBox(
          width: 72,
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  AnimatedContainer(
                    duration: AppMotion.of(context, AppMotion.fast),
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: selected ? AppColors.accent : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: AnimatedOpacity(
                        duration: AppMotion.of(context, AppMotion.fast),
                        opacity: selected ? 1 : 0.55,
                        child: provider.logoPath == null
                            ? Container(width: 52, height: 52, color: AppColors.surfaceHighest)
                            : Image.network(
                                "https://image.tmdb.org/t/p/w92${provider.logoPath}",
                                width: 52,
                                height: 52,
                                errorBuilder: (_, __, ___) =>
                                    Container(width: 52, height: 52, color: AppColors.surfaceHighest),
                              ),
                      ),
                    ),
                  ),
                  if (selected)
                    Positioned(
                      right: -4,
                      top: -4,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
                        child: const Icon(Icons.check_rounded, size: 14, color: AppColors.onAccent),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                provider.name,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? AppColors.textPrimary : AppColors.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Foglio dal profilo per cambiare i propri abbonamenti. Chiude restituendo true se ha salvato
class SubscriptionsSheet extends StatefulWidget {
  const SubscriptionsSheet({super.key});

  @override
  State<SubscriptionsSheet> createState() => _SubscriptionsSheetState();
}

class _SubscriptionsSheetState extends State<SubscriptionsSheet> {
  Set<int>? _selected;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    UserService().getPreferences().then((prefs) {
      if (mounted) setState(() => _selected = prefs.providerIds.toSet());
    }).catchError((Object e) {
      if (mounted) setState(() => _error = friendlyError(e));
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await UserService().savePreferences(providerIds: _selected!.toList());
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = friendlyError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("I tuoi abbonamenti", style: AppText.display(24)),
              const SizedBox(height: 6),
              const Text(
                "Ti mostriamo prima quello che puoi guardare senza pagare altro, e ti avvisiamo "
                "quando un titolo della tua lista arriva su una di queste piattaforme.",
                style: TextStyle(color: AppColors.textMuted, height: 1.45),
              ),
              const SizedBox(height: 20),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(_error!, style: const TextStyle(color: AppColors.error)),
                ),
              if (selected == null && _error == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (selected != null)
                SubscriptionPicker(
                  selected: selected,
                  onChanged: (next) => setState(() => _selected = next),
                ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: LoadingFilledButton(
                  label: "Salva",
                  isLoading: _saving,
                  onPressed: selected == null ? null : _save,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
