import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/api_config.dart';
import '../providers/auth_provider.dart';
import '../services/api_client.dart';
import '../services/match_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/common.dart';
import 'swipe_screen.dart';

// Entra in una stanza (da codice o da link) e apre la sala d'attesa o, se si è già partiti, lo swipe
Future<void> openRoom(BuildContext context, String roomCode) async {
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  try {
    final room = await MatchService().joinRoom(roomCode);
    navigator.push(MaterialPageRoute(
      builder: (_) => room.waiting
          ? MatchLobbyScreen(roomCode: roomCode, initialRoom: room)
          : SwipeScreen(roomCode: roomCode),
    ));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
  }
}

String spacedCode(String code) =>
    code.length == 6 ? "${code.substring(0, 3)} ${code.substring(3)}" : code;

// Sala d'attesa: si invita, si vede chi entra e chi ha creato la stanza dà il via
class MatchLobbyScreen extends StatefulWidget {
  final String roomCode;
  final RoomInfo? initialRoom;

  const MatchLobbyScreen({super.key, required this.roomCode, this.initialRoom});

  @override
  State<MatchLobbyScreen> createState() => _MatchLobbyScreenState();
}

class _MatchLobbyScreenState extends State<MatchLobbyScreen> {
  final MatchService _matchService = MatchService();
  late RoomInfo? _room = widget.initialRoom;
  Timer? _polling;
  bool _starting = false;
  bool _leftNotice = false;
  bool _left = false;

  String? get _myId => context.read<AuthProvider>().user?["id"]?.toString();
  bool get _isHost => _room != null && _room!.hostId == _myId;
  String get _link => ApiConfig.inviteLink(widget.roomCode);

  @override
  void initState() {
    super.initState();
    _refresh();
    _polling = Timer.periodic(const Duration(seconds: 3), (_) => _refresh());
  }

  @override
  void dispose() {
    _polling?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final room = await _matchService.getRoom(widget.roomCode);
      if (!mounted) return;
      setState(() => _room = room);
      if (!room.waiting) _goSwipe();
    } on ApiException catch (_) {
      // Riprovo al giro successivo
    } catch (_) {}
  }

  void _goSwipe() {
    if (_left || !mounted) return;
    _left = true;
    _polling?.cancel();
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => SwipeScreen(roomCode: widget.roomCode)),
    );
  }

  Future<void> _start() async {
    setState(() => _starting = true);
    try {
      await _matchService.start(widget.roomCode);
      _goSwipe();
    } catch (e) {
      if (!mounted) return;
      setState(() => _starting = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  void _copy(String text, String message) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  void _shareOnWhatsApp() {
    final text = "Scegliamo insieme cosa guardare su TwoSeats: entra nella stanza ${spacedCode(widget.roomCode)} → $_link";
    launchUrl(
      Uri.parse("https://wa.me/?text=${Uri.encodeComponent(text)}"),
      mode: LaunchMode.externalApplication,
    );
  }

  @override
  Widget build(BuildContext context) {
    final room = _room;
    final members = room?.members ?? [];
    final host = members.where((m) => m.host).map((m) => m.username).firstOrNull;

    return PopScope(
      // Uscendo la stanza resta aperta: lo dico, con il codice per rientrare
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop || _leftNotice || _left) return;
        _leftNotice = true;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text("La stanza resta aperta: rientri con il codice ${spacedCode(widget.roomCode)}."),
        ));
      },
      child: Scaffold(
      appBar: AppBar(title: const Text("Sala d'attesa")),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            Text("Invita chi guarda con te", style: AppText.display(28)),
            if (room != null && room.description.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(room.description, style: const TextStyle(color: AppColors.textMuted, fontSize: 15)),
            ],
            const SizedBox(height: 20),
            _buildInvite(),
            const SizedBox(height: 28),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text("Nella stanza", style: AppText.display(20)),
                const SizedBox(width: 8),
                Text(
                  "${members.length} di 8",
                  style: const TextStyle(color: AppColors.textFaint, fontFeatures: AppText.tabular),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final m in members)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: UserAvatar(username: m.username, size: 40, highlighted: m.userId == _myId),
                title: Text(m.userId == _myId ? "${m.username} (tu)" : m.username),
                subtitle: m.host
                    ? const Text("Ha creato la stanza", style: TextStyle(color: AppColors.textFaint))
                    : null,
              ),
            if (members.length < 2)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text("Aspettiamo che entri qualcuno…", style: TextStyle(color: AppColors.textMuted)),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 24),
            if (room == null)
              const Center(child: CircularProgressIndicator())
            else if (_isHost)
              LoadingFilledButton(
                label: members.length < 2 ? "Serve almeno un'altra persona" : "Si parte",
                icon: Icons.play_arrow_rounded,
                isLoading: _starting,
                onPressed: members.length < 2 ? null : _start,
              )
            else
              Text(
                "Aspettiamo che ${host ?? "chi ha creato la stanza"} dia il via. "
                "Lo swipe partirà da solo.",
                style: const TextStyle(color: AppColors.textMuted, height: 1.45),
              ),
          ],
        ),
      ),
    ),
    );
  }

  Widget _buildInvite() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Codice della stanza", style: TextStyle(color: AppColors.textMuted)),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: SelectableText(
                  spacedCode(widget.roomCode),
                  style: AppText.display(40).copyWith(
                    color: AppColors.accent,
                    fontFeatures: AppText.tabular,
                    letterSpacing: 2,
                  ),
                ),
              ),
              IconButton.outlined(
                tooltip: "Copia codice",
                icon: const Icon(Icons.copy_rounded),
                onPressed: () => _copy(widget.roomCode, "Codice copiato."),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Uno sotto l'altro: affiancati, sui telefoni stretti le etichette andavano a capo
          FilledButton.icon(
            onPressed: _shareOnWhatsApp,
            icon: const Icon(Icons.send_rounded, size: 18),
            label: const Text("Invita su WhatsApp", maxLines: 1),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => _copy(_link, "Link copiato: chi lo apre entra nella stanza."),
            icon: const Icon(Icons.link_rounded, size: 18),
            label: const Text("Copia il link", maxLines: 1),
          ),
        ],
      ),
    );
  }
}
