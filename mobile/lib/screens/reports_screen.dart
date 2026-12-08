import 'package:flutter/material.dart';
import '../services/moderation_service.dart';
import '../theme/app_theme.dart';
import '../utils/time_ago.dart';
import '../widgets/moderation.dart';
import '../widgets/ui/common.dart';
import 'user_profile_screen.dart';

// Pannello dei moderatori: le segnalazioni aperte, dalla più vecchia, con "Archivia" e "Togli"
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final ModerationService _service = ModerationService();
  late Future<List<ReportItem>> _future = _service.openReports();
  final Set<String> _busy = {};

  void _reload() => setState(() => _future = _service.openReports());

  Future<void> _decide(ReportItem item, String action) async {
    if (action == "REMOVE") {
      final what = switch (item.type) {
        "COMMENT" => "il commento",
        "USER" => "la foto profilo",
        _ => "la recensione",
      };
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text("Togliere $what?"),
          content: Text(switch (item.type) {
            "COMMENT" => "Il commento viene cancellato per tutti.",
            "USER" => "La foto viene tolta: al suo posto torna l'iniziale del nome.",
            _ => "Il testo della recensione viene cancellato per tutti. Il titolo resta nel diario dell'autore, con il voto.",
          }),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Annulla")),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text("Togli", style: TextStyle(color: AppColors.error)),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    setState(() => _busy.add(item.id));
    try {
      await _service.decide(item.id, action);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(action == "REMOVE" ? "Contenuto tolto." : "Segnalazione archiviata.")),
      );
      _reload();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    } finally {
      if (mounted) setState(() => _busy.remove(item.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Segnalazioni")),
      body: FutureBuilder<List<ReportItem>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: MessageState(
                icon: Icons.cloud_off_rounded,
                title: "Segnalazioni non disponibili",
                message: friendlyError(snapshot.error!),
                actionLabel: "Riprova",
                onAction: _reload,
                isError: true,
              ),
            );
          }
          final items = snapshot.data ?? [];
          if (items.isEmpty) {
            return const Center(
              child: MessageState(
                icon: Icons.verified_user_outlined,
                title: "Nessuna segnalazione",
                message: "Quando qualcuno segnala una recensione, un commento o un utente, lo trovi qui.",
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) => _ReportCard(
                item: items[index],
                busy: _busy.contains(items[index].id),
                onDecide: (action) => _decide(items[index], action),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  final ReportItem item;
  final bool busy;
  final ValueChanged<String> onDecide;

  const _ReportCard({required this.item, required this.busy, required this.onDecide});

  String get _kind => switch (item.type) {
        "COMMENT" => "Commento",
        "USER" => "Utente",
        _ => "Recensione",
      };

  @override
  Widget build(BuildContext context) {
    final who = item.reports > 1 ? "${item.reports} segnalazioni" : "Segnalato da ${item.reporter ?? "un ex utente"}";
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(_kind, style: AppText.display(15).copyWith(color: AppColors.accent)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  reportReasons[item.reason] ?? item.reason,
                  style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700),
                ),
              ),
              Text(timeAgo(item.createdAt), style: const TextStyle(color: AppColors.textFaint, fontSize: 13)),
            ],
          ),
          const SizedBox(height: 4),
          Text(who, style: const TextStyle(color: AppColors.textFaint, fontSize: 13)),
          if (item.note != null) ...[
            const SizedBox(height: 8),
            Text("“${item.note}”", style: const TextStyle(color: AppColors.textMuted, fontStyle: FontStyle.italic)),
          ],
          const SizedBox(height: 12),
          if (item.content == null)
            const Text("Il contenuto è già stato cancellato.", style: TextStyle(color: AppColors.textFaint))
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surfaceHigh,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (item.author != null)
                    // Link all'autore: pulsante vero, con un'area di tocco comoda
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 40),
                        alignment: Alignment.centerLeft,
                      ),
                      onPressed: item.authorId == null
                          ? null
                          : () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => UserProfileScreen(
                                    userId: item.authorId!,
                                    initialUsername: item.author,
                                  ),
                                ),
                              ),
                      child: Text(
                        item.title == null ? item.author! : "${item.author} · ${item.title}",
                        style: const TextStyle(color: AppColors.accent, fontWeight: FontWeight.w700),
                      ),
                    ),
                  // Utente segnalato: la sua foto profilo, l'unica cosa che qui si può togliere
                  if (item.type == "USER" && item.authorAvatarVersion != null && item.authorId != null) ...[
                    const SizedBox(height: 8),
                    UserAvatar(
                      username: item.author ?? "",
                      size: 72,
                      userId: item.authorId,
                      avatarVersion: item.authorAvatarVersion,
                    ),
                  ],
                  if (item.type != "USER") ...[
                    const SizedBox(height: 6),
                    Text(item.content!, style: const TextStyle(color: AppColors.textBody, height: 1.4)),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 12),
          if (busy)
            const Align(
              alignment: Alignment.centerRight,
              child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton(onPressed: () => onDecide("DISMISS"), child: const Text("Archivia")),
                if (item.canRemove) ...[
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: AppColors.error),
                    onPressed: () => onDecide("REMOVE"),
                    child: const Text("Togli"),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}
