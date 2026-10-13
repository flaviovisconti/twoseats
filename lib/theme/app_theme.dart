import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// "Luce di proiezione": sala buia (grafite calda) e un solo accento,
// l'ambra della lampada del proiettore. Il resto del colore arriva dalle locandine.
class AppColors {
  static const Color background = Color(0xFF141210);
  static const Color surface = Color(0xFF1C1916);
  static const Color surfaceHigh = Color(0xFF25211D);
  static const Color surfaceHighest = Color(0xFF2F2A25);
  static const Color line = Color(0xFF3A342E);
  // Contorni che devono leggersi (stelle vuote, controlli): almeno 3:1 sullo sfondo
  static const Color lineStrong = Color(0xFF746A60);

  static const Color textPrimary = Color(0xFFF2EDE6);
  static const Color textBody = Color(0xFFE0D9CF);
  static const Color textMuted = Color(0xFFB0A79C);
  // Il grigio più tenue: resta sopra 4.5:1 anche sulle superfici più chiare
  static const Color textFaint = Color(0xFF9C9388);

  static const Color accent = Color(0xFFF2A93B);
  static const Color onAccent = Color(0xFF1F1608);

  static const Color error = Color(0xFFEF7A62);
}

// Regole di forma: card 16, campi 12, locandine 8, pulsanti e chip a pillola
class AppRadius {
  static const double card = 16;
  static const double field = 12;
  static const double poster = 8;
  static const double sheet = 24;
}

// Movimento: ease-out deciso, durate brevi (sotto i 300ms per l'interfaccia)
class AppMotion {
  static const Curve easeOut = Cubic(0.23, 1, 0.32, 1);
  static const Duration press = Duration(milliseconds: 120);
  static const Duration fast = Duration(milliseconds: 200);
  static const Duration tint = Duration(milliseconds: 320);

  // Rispetta l'impostazione di sistema "riduci animazioni"
  static Duration of(BuildContext context, Duration duration) {
    return MediaQuery.of(context).disableAnimations ? Duration.zero : duration;
  }
}

class AppText {
  // Voce "display": titoli dei film, delle schermate e numeri grandi
  static TextStyle display(double size, {FontWeight weight = FontWeight.w700}) {
    return GoogleFonts.bricolageGrotesque(
      fontSize: size,
      fontWeight: weight,
      color: AppColors.textPrimary,
      letterSpacing: -0.02 * size,
      height: 1.1,
    );
  }

  // Cifre a larghezza fissa per contatori, codici e date
  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];
}

class AppTheme {
  static ThemeData dark() {
    final base = ThemeData(brightness: Brightness.dark, useMaterial3: true);
    final body = GoogleFonts.figtreeTextTheme(base.textTheme).apply(
      bodyColor: AppColors.textBody,
      displayColor: AppColors.textPrimary,
    );

    final textTheme = body.copyWith(
      displaySmall: AppText.display(36),
      headlineMedium: AppText.display(28),
      headlineSmall: AppText.display(24),
      titleLarge: AppText.display(20),
      titleMedium: body.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      ),
      bodyLarge: body.bodyLarge?.copyWith(height: 1.5),
      bodyMedium: body.bodyMedium?.copyWith(height: 1.45),
      labelLarge: body.labelLarge?.copyWith(fontWeight: FontWeight.w700),
    );

    const scheme = ColorScheme.dark(
      primary: AppColors.accent,
      onPrimary: AppColors.onAccent,
      secondary: AppColors.accent,
      onSecondary: AppColors.onAccent,
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
      onSurfaceVariant: AppColors.textMuted,
      surfaceContainerLowest: AppColors.background,
      surfaceContainerLow: AppColors.surface,
      surfaceContainer: AppColors.surface,
      surfaceContainerHigh: AppColors.surfaceHigh,
      surfaceContainerHighest: AppColors.surfaceHighest,
      outline: AppColors.line,
      outlineVariant: AppColors.line,
      error: AppColors.error,
      onError: AppColors.onAccent,
    );

    const pill = StadiumBorder();
    const buttonPadding = EdgeInsets.symmetric(horizontal: 24, vertical: 16);
    final buttonText = textTheme.labelLarge?.copyWith(fontSize: 16);

    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      textTheme: textTheme,
      splashFactory: InkSparkle.splashFactory,
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: AppColors.accent,
        selectionColor: AppColors.accent.withOpacity(0.35),
        selectionHandleColor: AppColors.accent,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: AppText.display(22),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.accent.withOpacity(0.16),
        height: 68,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? AppColors.accent : AppColors.textMuted,
            size: 24,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelMedium?.copyWith(
            color: selected ? AppColors.textPrimary : AppColors.textMuted,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.accent.withOpacity(0.16),
        selectedIconTheme: const IconThemeData(color: AppColors.accent, size: 24),
        unselectedIconTheme: const IconThemeData(color: AppColors.textMuted, size: 24),
        selectedLabelTextStyle: textTheme.labelMedium?.copyWith(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelTextStyle: textTheme.labelMedium?.copyWith(color: AppColors.textMuted),
      ),
      // Un solo aspetto per le scelte a segmenti (Film / Serie TV) in tutta l'app
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: AppColors.accent,
          selectedForegroundColor: AppColors.onAccent,
          foregroundColor: AppColors.textBody,
          side: const BorderSide(color: AppColors.line),
          textStyle: textTheme.labelLarge,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 12),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: AppColors.onAccent,
          disabledBackgroundColor: AppColors.surfaceHighest,
          disabledForegroundColor: AppColors.textFaint,
          padding: buttonPadding,
          minimumSize: const Size(64, 52),
          shape: pill,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          disabledForegroundColor: AppColors.textFaint,
          side: const BorderSide(color: AppColors.line, width: 1.5),
          padding: buttonPadding,
          minimumSize: const Size(64, 52),
          shape: pill,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.accent,
          shape: pill,
          textStyle: textTheme.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceHigh,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        labelStyle: const TextStyle(color: AppColors.textMuted),
        floatingLabelStyle: WidgetStateTextStyle.resolveWith((states) {
          return TextStyle(
            color: states.contains(WidgetState.error)
                ? AppColors.error
                : states.contains(WidgetState.focused)
                    ? AppColors.accent
                    : AppColors.textMuted,
            fontWeight: FontWeight.w600,
          );
        }),
        hintStyle: const TextStyle(color: AppColors.textFaint),
        prefixIconColor: AppColors.textMuted,
        // Più aria sopra il testo: l'etichetta fissa in alto non schiaccia il campo
        contentPadding: const EdgeInsets.fromLTRB(16, 22, 16, 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: const BorderSide(color: Colors.transparent),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: const BorderSide(color: AppColors.accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: const BorderSide(color: AppColors.error, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: const BorderSide(color: AppColors.error, width: 1.5),
        ),
        errorStyle: const TextStyle(color: AppColors.error),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: AppColors.line,
        shape: RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titleTextStyle: AppText.display(20),
        contentTextStyle: textTheme.bodyMedium,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.surfaceHighest,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: AppColors.textPrimary,
        ),
        actionTextColor: AppColors.accent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surfaceHigh,
        selectedColor: AppColors.accent,
        disabledColor: AppColors.surfaceHigh,
        labelStyle: textTheme.labelLarge?.copyWith(color: AppColors.textBody),
        secondaryLabelStyle:
            textTheme.labelLarge?.copyWith(color: AppColors.onAccent),
        checkmarkColor: AppColors.onAccent,
        side: const BorderSide(color: AppColors.line),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? AppColors.onAccent
              : AppColors.textMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? AppColors.accent
              : AppColors.surfaceHighest;
        }),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.accent,
        linearTrackColor: AppColors.surfaceHighest,
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.line,
        thickness: 1,
        space: 1,
      ),
      iconTheme: const IconThemeData(color: AppColors.textMuted),
    );
  }
}
