import 'package:flutter/material.dart';
import '../../models/feed_post.dart';
import '../../theme/app_theme.dart';
import '../ui/poster_image.dart';
import '../ui/star_rating.dart';
import 'share_preview_screen.dart';

// La propria recensione come immagine da storia
class ReviewShareCard extends StatelessWidget {
  final FeedPost post;

  const ReviewShareCard({super.key, required this.post});

  @override
  Widget build(BuildContext context) {
    final text = post.reviewText?.trim() ?? "";
    // Lo spoiler non finisce in un'immagine che chiunque può vedere
    final quote = post.hasSpoilers == true ? "" : text;

    return ShareBackdrop(
      posterPath: post.posterPath,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 40, 28, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.poster),
                  boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 30, offset: Offset(0, 14))],
                ),
                child: PosterImage(
                  posterPath: post.posterPath,
                  title: post.movieTitle,
                  width: 168,
                  height: 252,
                ),
              ),
            ),
            const SizedBox(height: 28),
            Text(
              post.movieTitle ?? "",
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.display(28).copyWith(height: 1.1),
            ),
            const SizedBox(height: 10),
            if (!post.isUnrated) StarRating(rating: post.rating, size: 22),
            const SizedBox(height: 18),
            if (quote.isNotEmpty)
              Expanded(
                child: Text(
                  "“$quote”",
                  maxLines: 7,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.textBody, fontSize: 15, height: 1.5),
                ),
              )
            else
              const Spacer(),
            const SizedBox(height: 16),
            ShareSignature(username: post.username),
          ],
        ),
      ),
    );
  }
}
