import 'package:flutter/material.dart';
import '../services/user_service.dart';
import '../theme/app_theme.dart';
import 'ui/common.dart';

// Segnalazioni e blocchi, usati da recensioni, commenti e profili

// Motivi di segnalazione, anche per il pannello dei moderatori
const Map<String, String> reportReasons = {
  "SPOILER": "Spoiler non segnalato",
  "OFFENSIVE": "Offensivo, odio o molestie",
  "SPAM": "Spam o pubblicità",
  "OTHER": "Altro",
};

// Foglio per segnalare un contenuto. type: LOG, COMMENT, USER
Future<void> showReportSheet(BuildContext context, {required String type, required String targetId}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => _ReportSheet(type: type, targetId: targetId),
  );
}

// Chiede conferma e blocca. Restituisce true se l'utente è stato bloccato
Future<bool> confirmBlock(BuildContext context, {required String userId, required String username}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text("Bloccare $username?"),
      content: const Text(
        "Non vedrete più le recensioni e i commenti l'uno dell'altro, e non potrete seguirvi. "
        "Non riceverà nessun avviso. Puoi sbloccarlo dalle impostazioni.",
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Annulla")),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text("Blocca", style: TextStyle(color: AppColors.error)),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return false;
  try {
    await UserService().block(userId);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("$username è bloccato.")));
    }
    return true;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
    return false;
  }
}

class _ReportSheet extends StatefulWidget {
  final String type;
  final String targetId;

  const _ReportSheet({required this.type, required this.targetId});

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  final TextEditingController _note = TextEditingController();
  String? _reason;
  bool _sending = false;

  String get _what => switch (widget.type) {
        "COMMENT" => "il commento",
        "USER" => "l'utente",
        _ => "la recensione",
      };

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    try {
      await UserService().report(widget.type, widget.targetId, _reason!, note: _note.text);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.showSnackBar(const SnackBar(content: Text("Grazie, controlleremo la segnalazione.")));
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Segnala $_what", style: AppText.display(24)),
              const SizedBox(height: 6),
              const Text(
                "La segnalazione è anonima: chi l'ha scritto non saprà chi l'ha inviata.",
                style: TextStyle(color: AppColors.textMuted),
              ),
              const SizedBox(height: 12),
              for (final entry in reportReasons.entries)
                RadioListTile<String>(
                  value: entry.key,
                  groupValue: _reason,
                  onChanged: (value) => setState(() => _reason = value),
                  title: Text(entry.value),
                  contentPadding: EdgeInsets.zero,
                ),
              const SizedBox(height: 8),
              TextField(
                controller: _note,
                maxLength: 500,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: "Dettagli (facoltativi)"),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: LoadingFilledButton(
                  label: "Invia segnalazione",
                  isLoading: _sending,
                  onPressed: _reason == null ? null : _send,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
