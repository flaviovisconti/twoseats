import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/post_comment.dart';
import '../providers/auth_provider.dart';
import '../services/social_service.dart';
import '../theme/app_theme.dart';
import '../utils/time_ago.dart';
import 'moderation.dart';
import 'ui/common.dart';

class CommentsBottomSheet extends StatefulWidget {
  final String logId;

  // Avvisa la card del post quando il numero di commenti cambia
  final ValueChanged<int> onCountChanged;

  const CommentsBottomSheet({
    super.key,
    required this.logId,
    required this.onCountChanged,
  });

  @override
  State<CommentsBottomSheet> createState() => _CommentsBottomSheetState();
}

class _CommentsBottomSheetState extends State<CommentsBottomSheet> {
  final SocialService _socialService = SocialService();
  final TextEditingController _textController = TextEditingController();

  List<PostComment> _comments = [];
  bool _isLoading = true;
  bool _isSending = false;
  String? _error;

  String? get _userId => context.read<AuthProvider>().user?["id"]?.toString();

  @override
  void initState() {
    super.initState();
    _loadComments();
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _loadComments() async {
    try {
      final comments = await _socialService.getComments(widget.logId);
      if (!mounted) return;
      setState(() {
        _comments = comments;
        _isLoading = false;
      });
      widget.onCountChanged(_comments.length);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = "Impossibile caricare i commenti";
        _isLoading = false;
      });
    }
  }

  Future<void> _sendComment() async {
    final text = _textController.text.trim();
    final userId = _userId;
    if (text.isEmpty || userId == null || _isSending) return;

    setState(() => _isSending = true);

    try {
      final comment =
          await _socialService.addComment(widget.logId, text);
      if (!mounted) return;
      setState(() {
        _comments.add(comment);
        _textController.clear();
      });
      widget.onCountChanged(_comments.length);
    } catch (e) {
      _showError("Commento non inviato. Riprova.");
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _deleteComment(PostComment comment) async {
    final userId = _userId;
    if (userId == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Eliminare il commento?"),
        content: const Text("Non potrai recuperarlo."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Annulla"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Elimina",
                style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _socialService.deleteComment(comment.id);
      if (!mounted) return;
      setState(() => _comments.remove(comment));
      widget.onCountChanged(_comments.length);
    } catch (e) {
      _showError("Impossibile eliminare il commento. Riprova.");
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Sposta il pannello sopra la tastiera
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Text("Commenti", style: AppText.display(22)),
            ),
            const Divider(),
            Expanded(child: _buildList()),
            const Divider(),
            _buildInput(),
          ],
        ),
      ),
    );
  }

  Widget _buildList() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: MessageState(
          icon: Icons.cloud_off_rounded,
          title: "Commenti non disponibili",
          message: "Controlla la connessione e riprova.",
          actionLabel: "Riprova",
          onAction: () {
            setState(() {
              _error = null;
              _isLoading = true;
            });
            _loadComments();
          },
          isError: true,
        ),
      );
    }

    if (_comments.isEmpty) {
      return const Center(
        child: MessageState(
          icon: Icons.chat_bubble_outline_rounded,
          title: "Nessun commento",
          message: "Scrivi tu il primo.",
        ),
      );
    }

    final myId = _userId;

    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _comments.length,
      itemBuilder: (context, index) {
        final comment = _comments[index];
        final isMine = comment.userId == myId;

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 8, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              UserAvatar(username: comment.username, size: 32, userId: comment.userId, avatarVersion: comment.avatarVersion),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            comment.username,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          timeAgo(comment.createdAt),
                          style: const TextStyle(
                              color: AppColors.textFaint, fontSize: 12),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      comment.text,
                      style: const TextStyle(
                        color: AppColors.textBody,
                        fontSize: 14,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              if (isMine)
                IconButton(
                  tooltip: "Elimina commento",
                  icon: const Icon(Icons.delete_outline_rounded, size: 20),
                  onPressed: () => _deleteComment(comment),
                )
              else
                PopupMenuButton<String>(
                  tooltip: "Altre azioni",
                  icon: const Icon(Icons.more_horiz_rounded, size: 20, color: AppColors.textMuted),
                  onSelected: (value) async {
                    if (value == "report") {
                      showReportSheet(context, type: "COMMENT", targetId: comment.id);
                    } else if (await confirmBlock(context,
                        userId: comment.userId, username: comment.username)) {
                      _loadComments();
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: "report", child: Text("Segnala commento")),
                    PopupMenuItem(value: "block", child: Text("Blocca ${comment.username}")),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildInput() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _textController,
                maxLength: 1000,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendComment(),
                decoration: InputDecoration(
                  hintText: "Aggiungi un commento",
                  counterText: "",
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(999),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(999),
                    borderSide: const BorderSide(color: Colors.transparent),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(999),
                    borderSide:
                        const BorderSide(color: AppColors.accent, width: 1.5),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            IconButton.filled(
              tooltip: "Invia",
              onPressed: _isSending ? null : _sendComment,
              style: IconButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: AppColors.onAccent,
                disabledBackgroundColor: AppColors.surfaceHighest,
              ),
              icon: _isSending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.arrow_upward_rounded),
            ),
          ],
        ),
      ),
    );
  }
}
