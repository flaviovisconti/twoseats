import 'package:cinemapp_mobile/models/feed_post.dart';
import 'package:cinemapp_mobile/models/movie.dart';
import 'package:cinemapp_mobile/models/year_recap.dart';
import 'package:cinemapp_mobile/providers/auth_provider.dart';
import 'package:cinemapp_mobile/screens/results_screen.dart';
import 'package:cinemapp_mobile/services/match_service.dart';
import 'package:cinemapp_mobile/widgets/feed_post_card.dart';
import 'package:cinemapp_mobile/widgets/share/review_share_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

FeedPost _post({double rating = 4.5, bool spoiler = false, List<String> watchedWith = const []}) => FeedPost(
      logId: "log-1",
      userId: "user-2",
      username: "bruno",
      tmdbId: "27205",
      movieTitle: "Inception",
      posterPath: "/poster.jpg",
      rating: rating,
      reviewText: "Il finale resta aperto.",
      watchDate: "2026-10-01",
      isRewatch: false,
      hasSpoilers: spoiler,
      likeCount: 0,
      commentCount: 0,
      likedByMe: false,
      watchedWith: watchedWith,
    );

Movie _movie(String id) => Movie(
      id: id,
      title: "Film $id",
      overview: "",
      posterPath: "/$id.jpg",
      releaseDate: "2024-01-01",
      voteAverage: 7,
    );

Widget _wrap(Widget child) {
  return ChangeNotifierProvider(
    create: (_) => AuthProvider(),
    child: MaterialApp(theme: ThemeData.dark(useMaterial3: true), home: child),
  );
}

// I caratteri di Google e le immagini non si scaricano nei test: quegli errori non c'entrano col layout
Future<List<Object>> _collectErrors(Future<void> Function() body) async {
  final errors = <Object>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    final text = details.exception.toString();
    if (!text.contains("GoogleFonts") && !text.contains("HTTP request failed")) errors.add(details.exception);
  };
  await body();
  FlutterError.onError = previous;
  return errors;
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets("visione scelta nel Match e non votata", (tester) async {
    final errors = await _collectErrors(() async {
      await tester.pumpWidget(_wrap(Scaffold(
        body: ListView(children: [FeedPostCard(post: _post(rating: 0, watchedWith: ["anna", "carla"]))]),
      )));
      await tester.pump(const Duration(milliseconds: 400));
    });
    expect(errors, isEmpty, reason: errors.join("\n\n"));
    expect(find.text("Scelto nel Match con anna e carla"), findsOneWidget);
    expect(find.text("Non ancora votato"), findsOneWidget);
  });

  testWidgets("la card da condividere non mostra gli spoiler", (tester) async {
    final errors = await _collectErrors(() async {
      await tester.pumpWidget(_wrap(Center(
        child: SizedBox(width: 360, height: 640, child: ReviewShareCard(post: _post(spoiler: true))),
      )));
      await tester.pump(const Duration(milliseconds: 400));
    });
    expect(errors, isEmpty, reason: errors.join("\n\n"));
    // Il titolo c'è (anche nella locandina di riserva), il testo con spoiler no
    expect(find.text("Inception"), findsWidgets);
    expect(find.textContaining("Il finale resta aperto"), findsNothing);
  });

  testWidgets("risultati di gruppo: tutti e maggioranza", (tester) async {
    final status = MatchStatus(
      round: 1,
      complete: true,
      finishedCount: 3,
      memberCount: 3,
      participants: 3,
      matchedTmdbIds: ["1"],
      majorityTmdbIds: ["2"],
      likeCounts: {"1": 3, "2": 2},
    );
    // Schermo alto: entrambe le sezioni restano visibili senza scorrere
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final errors = await _collectErrors(() async {
      await tester.pumpWidget(_wrap(ResultsScreen(
        status: status,
        movies: [_movie("1"), _movie("2"), _movie("3")],
        roomCode: "123456",
      )));
      await tester.pump(const Duration(milliseconds: 400));
    });
    expect(errors, isEmpty, reason: errors.join("\n\n"));
    expect(find.text("Piacciono a tutti"), findsOneWidget);
    expect(find.text("Piacciono alla maggioranza"), findsOneWidget);
    expect(find.text("2 su 3"), findsOneWidget);
    expect(find.text("Lo guardiamo"), findsNWidgets(2));

    // Chiudo la schermata: si ferma il controllo periodico della scelta
    await tester.pumpWidget(const SizedBox());
  });

  test("esito e riepilogo si leggono dal JSON del backend", () {
    final status = MatchStatus.fromJson({
      "round": 2,
      "complete": true,
      "finishedCount": 4,
      "memberCount": 4,
      "participants": 4,
      "matchedTmdbIds": ["10"],
      "majorityTmdbIds": ["20", "30"],
      "likeCounts": {"10": 4, "20": 3},
      "pickedTmdbId": "10",
    });
    expect(status.majorityTmdbIds, ["20", "30"]);
    expect(status.likeCounts["20"], 3);
    expect(status.pickedTmdbId, "10");

    final recap = YearRecap.fromJson({
      "year": 2026,
      "username": "anna",
      "titles": 12,
      "films": 9,
      "series": 2,
      "totalMinutes": 1100,
      "averageRating": 3.8,
      "reviews": 4,
      "fromMatch": 3,
      "topGenres": [
        {"name": "Dramma", "count": 5}
      ],
      "busiestMonth": {"month": "2026-03", "label": "marzo", "count": 4},
      "topRated": [
        {"tmdbId": "1", "mediaType": "movie", "title": "Film 1", "posterPath": "/1.jpg", "rating": 5}
      ],
    });
    expect(recap.busiestMonth, "marzo");
    expect(recap.topRated.single.rating, 5);
    expect(recap.topDirector, isNull);
  });
}
