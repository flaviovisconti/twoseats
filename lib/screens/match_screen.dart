import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/match_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/auth_layout.dart';
import '../widgets/ui/common.dart';
import 'swipe_screen.dart';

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

  String? _currentUserId() {
    final user = context.read<AuthProvider>().user;
    if (user == null) return null;
    final id = user["id"];
    return id?.toString();
  }

  Future<void> _createRoom() async {
    final userId = _currentUserId();
    if (userId == null) return;

    setState(() {
      _isCreating = true;
      _errorMessage = null;
    });

    try {
      final roomCode = await _matchService.createRoom(userId);
      if (!mounted) return;
      _showRoomCreatedDialog(roomCode);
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

  void _showRoomCreatedDialog(String roomCode) {
    showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("La stanza è pronta", style: AppText.display(26)),
                const SizedBox(height: 6),
                const Text(
                  "Manda questo codice a chi guarda il film con te.",
                  style: TextStyle(color: AppColors.textMuted, fontSize: 15),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: SelectableText(
                        _spacedCode(roomCode),
                        style: AppText.display(44).copyWith(
                          color: AppColors.accent,
                          fontFeatures: AppText.tabular,
                          letterSpacing: 2,
                        ),
                      ),
                    ),
                    IconButton.outlined(
                      tooltip: "Copia codice",
                      icon: const Icon(Icons.copy_rounded),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: roomCode));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text("Codice copiato.")),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => SwipeScreen(roomCode: roomCode),
                        ),
                      );
                    },
                    child: const Text("Entra nella stanza"),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // "482913" -> "482 913", più facile da leggere ad alta voce
  String _spacedCode(String code) {
    if (code.length != 6) return code;
    return "${code.substring(0, 3)} ${code.substring(3)}";
  }

  Future<void> _joinRoom() async {
    final userId = _currentUserId();
    final roomCode = _roomCodeController.text.trim();
    if (userId == null || roomCode.isEmpty) return;

    setState(() {
      _isJoining = true;
      _errorMessage = null;
    });

    try {
      await _matchService.joinRoom(roomCode, userId);
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => SwipeScreen(roomCode: roomCode),
        ),
      );
    } on MatchException catch (e) {
      setState(() {
        _errorMessage = e.message;
      });
    } catch (e) {
      setState(() {
        _errorMessage = friendlyError(e);
      });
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
                "Scorrete dieci film a testa. Alla fine vedete solo quelli che piacciono a entrambi.",
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 16,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 32),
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
}
