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

  const ReviewBottomSheet({
    super.key,
    required this.tmdbId,
    required this.mediaType,
    required this.movieTitle,
  });

  @override
  State<ReviewBottomSheet> createState() => _ReviewBottomSheetState();
}

class _ReviewBottomSheetState extends State<ReviewBottomSheet> {
  final SocialService _socialService = SocialService();
  final TextEditingController _reviewController = TextEditingController();

  double _rating = 0;
  bool _isRewatch = false;
  bool _hasSpoilers = false;
  bool _isPublishing = false;

  Future<void> _publish() async {
    final user = context.read<AuthProvider>().user;
    final userId = user?["id"]?.toString();
    if (userId == null || _rating == 0) return;

    setState(() {
      _isPublishing = true;
    });

    try {
      await _socialService.createLogPost(
        userId,
        widget.tmdbId,
        widget.mediaType,
        _rating,
        _reviewController.text.trim(),
        _isRewatch,
        _hasSpoilers,
      );
      if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        // true: la scheda del film ricarica le recensioni
        Navigator.pop(context, true);
        messenger.showSnackBar(
          const SnackBar(content: Text("Visione registrata nel tuo diario.")),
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
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: LoadingFilledButton(
                  label: "Pubblica",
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
