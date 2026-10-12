import 'package:flutter/material.dart';
import '../../config/genres.dart';
import '../../services/user_service.dart';
import '../../theme/app_theme.dart';
import 'common.dart';

// Foglio per scegliere i generi preferiti (usati dai consigli della Home).
// Chiude restituendo true se ha salvato.
class GenrePreferencesSheet extends StatefulWidget {
  const GenrePreferencesSheet({super.key});

  @override
  State<GenrePreferencesSheet> createState() => _GenrePreferencesSheetState();
}

class _GenrePreferencesSheetState extends State<GenrePreferencesSheet> {
  final UserService _userService = UserService();
  Set<int>? _selected; // null finché non sono caricate
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _userService.getPreferences().then((prefs) {
      if (mounted) setState(() => _selected = prefs.genreIds.toSet());
    }).catchError((Object e) {
      if (mounted) setState(() => _error = friendlyError(e));
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await _userService.savePreferences(genreIds: _selected!.toList());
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
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Generi preferiti", style: AppText.display(24)),
            const SizedBox(height: 6),
            const Text(
              "Li usiamo per i consigli finché hai pochi voti.",
              style: TextStyle(color: AppColors.textMuted),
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
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final g in appGenres)
                    FilterChip(
                      label: Text(g.name),
                      selected: selected.contains(g.id),
                      showCheckmark: false,
                      onSelected: (on) => setState(() {
                        on ? selected.add(g.id) : selected.remove(g.id);
                      }),
                      labelStyle: TextStyle(
                        color: selected.contains(g.id) ? AppColors.onAccent : AppColors.textBody,
                        fontWeight: FontWeight.w700,
                      ),
                      side: BorderSide(
                        color: selected.contains(g.id) ? AppColors.accent : AppColors.line,
                      ),
                    ),
                ],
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
    );
  }
}
