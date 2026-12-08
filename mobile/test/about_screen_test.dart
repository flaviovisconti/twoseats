import 'package:cinemapp_mobile/screens/about_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets("la schermata Informazioni mostra il logo e la frase di TMDB", (tester) async {
    final errors = <Object>[];
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      if (!details.exception.toString().contains("GoogleFonts")) errors.add(details.exception);
    };

    await tester.pumpWidget(MaterialApp(theme: ThemeData.dark(useMaterial3: true), home: const AboutScreen()));
    await tester.pumpAndSettle();
    FlutterError.onError = previous;

    expect(errors, isEmpty, reason: errors.join("\n\n"));
    expect(find.byType(SvgPicture), findsOneWidget);
    expect(find.textContaining("non è approvato né certificato da TMDB"), findsOneWidget);
  });
}
