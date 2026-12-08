import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/social_service.dart';
import '../theme/app_theme.dart';
import 'ui/common.dart';
import 'ui/star_rating.dart';

class ReviewBottomSheet extends StatefulWidget {
  final String tmdbId;
  final String mediaType;
  final String movieTitle;

  // Modifica di una visione già nel diario (es. scelta nel Match e da votare)
  final String? logId;
  final double initialRating;
  final String? initialText;
  final bool initialSpoilers;
  final bool initialRewatch;

  const ReviewBottomSheet({
    super.key,
    required this.tmdbId,
    required this.mediaType,
    required this.movieTitle,
    this.logId,
    this.initialRating = 0,
    this.initialText,
    this.initialSpoilers = false,
    this.initialRewatch = false,
  });

  @override
  State<ReviewBottomSheet> createState() => _ReviewBottomSheetState();
}

class _ReviewBottomSheetState extends State<ReviewBottomSheet> {
  final SocialService _socialService = SocialService();
  late final TextEditingController _reviewController =
      TextEditingController(text: widget.initialText ?? "");

  late double _rating = widget.initialRating;
  late bool _isRewatch = widget.initialRewatch;
  late bool _hasSpoilers = widget.initialSpoilers;
  bool _isPublishing = false;

  bool get _editing => widget.logId != null;

  Future<void> _publish() async {
    final user = context.read<AuthProvider>().user;
    final userId = user?["id"]?.toString();
    if (userId == null || _rating == 0) return;

    setState(() {
      _isPublishing = true;
    });

    try {
      if (_editing) {
        await _socialService.updateLog(
          widget.logId!,
          rating: _rating,
          text: _reviewController.text.trim(),
          hasSpoilers: _hasSpoilers,
          isRewatch: _isRewatch,
        );
      } else {
        await _socialService.createLogPost(
          widget.tmdbId,
          widget.mediaType,
          _rating,
          _reviewController.text.trim(),
          _isRewatch,
          _hasSpoilers,
        );
      }
      if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        // true: chi ha aperto il foglio ricarica recensioni o diario
        Navigator.pop(context, true);
        messenger.showSnackBar(
          SnackBar(content: Text(_editing ? "Visione aggiornata." : "Visione registrata nel tuo diario.")),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyError(e))),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isPublishing = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.movieTitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.display(26),
              ),
              const SizedBox(height: 4),
              const Text(
                "Com'era?",
                style: TextStyle(color: AppColors.textMuted, fontSize: 15),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  StarRatingInput(
                    value: _rating,
                    onChanged: (value) => setState(() => _rating = value),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    _rating == 0 ? "" : formatRating(_rating),
                    style: AppText.display(24).copyWith(
                      color: AppColors.accent,
                      fontFeatures: AppText.tabular,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                _rating == 0
                    ? "Tocca o trascina sulle stelle per dare un voto"
                    : "Tocca la metà sinistra di una stella per il mezzo voto",
                style: const TextStyle(color: AppColors.textFaint, fontSize: 12),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _reviewController,
                minLines: 3,
                maxLines: 6,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: "Recensione (facoltativa)",
                  hintText: "Cosa ti è rimasto del film?",
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                value: _isRewatch,
                onChanged: (value) => setState(() => _isRewatch = value),
                title: const Text("L'avevo già visto"),
                subtitle: const Text(
                  "Segna questa visione come rewatch",
                  style: TextStyle(color: AppColors.textFaint),
                ),
                contentPadding: EdgeInsets.zero,
              ),
              SwitchListTile(
                value: _hasSpoilers,
                onChanged: (value) => setState(() => _hasSpoilers = value),
                title: const Text("Contiene spoiler"),
                subtitle: const Text(
                  "Gli altri lo vedranno sfocato finché non lo toccano",
                  style: TextStyle(color: AppColors.textFaint),
                ),
                contentPadding: EdgeInsets.zero,
              ),
              const SizedBox(height: 12),
              // Chi vede la voce del diario: detto prima di salvare, non scoperto dopo
              const Row(
                children: [
                  Icon(Icons.group_outlined, size: 18, color: AppColors.textMuted),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      "Voto e recensione sono visibili ai tuoi follower e nella scheda del titolo.",
                      style: TextStyle(color: AppColors.textMuted, fontSize: 13, height: 1.35),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: LoadingFilledButton(
                  label: _editing ? "Salva le modifiche" : "Salva nel diario",
                  isLoading: _isPublishing,
                  onPressed: _rating == 0 ? null : _publish,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
