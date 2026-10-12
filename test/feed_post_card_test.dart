import 'package:cinemapp_mobile/models/feed_post.dart';
import 'package:cinemapp_mobile/providers/auth_provider.dart';
import 'package:cinemapp_mobile/widgets/feed_post_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

FeedPost _post({bool spoiler = false}) => FeedPost(
      logId: "log-1",
      userId: "user-2",
      username: "bruno",
      tmdbId: "27205",
      movieTitle: "Inception",
      posterPath: "/poster.jpg",
      rating: 4.5,
      reviewText: "Il finale resta aperto.",
      watchDate: "2026-10-01",
      createdAt: DateTime(2026, 10, 1),
      isRewatch: false,
      hasSpoilers: spoiler,
      likeCount: 2,
      commentCount: 1,
      likedByMe: false,
    );

Widget _wrap(Widget child) {
  return ChangeNotifierProvider(
    create: (_) => AuthProvider(),
    child: MaterialApp(
      // Tema di base: nei test i caratteri di Google non si possono scaricare
      theme: ThemeData.dark(useMaterial3: true),
      home: Scaffold(body: ListView(children: [child])),
    ),
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  // Gli errori dei caratteri non scaricabili non c'entrano col layout: li ignoro
  bool isFontError(Object error) => error.toString().contains("GoogleFonts");

  for (final showMovie in [true, false]) {
    for (final spoiler in [false, true]) {
      testWidgets("card con film=$showMovie spoiler=$spoiler si costruisce senza errori",
          (tester) async {
        final errors = <Object>[];
        final previous = FlutterError.onError;
        FlutterError.onError = (details) {
          if (!isFontError(details.exception)) errors.add(details.exception);
        };

        await tester.pumpWidget(
          _wrap(FeedPostCard(post: _post(spoiler: spoiler), showMovie: showMovie)),
        );
        await tester.pump(const Duration(milliseconds: 400));

        FlutterError.onError = previous;
        expect(errors, isEmpty, reason: errors.join("\n\n"));
      });
    }
  }
}
