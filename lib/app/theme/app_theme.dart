import 'package:material_ui/material_ui.dart';

class WakeQuestColors {
  // Neo-Brutalist Light Canvas & Ink
  static const Color canvas = Color(0xFFFAF8F4);
  static const Color card = Color(0xFFFFFFFF);
  static const Color surfaceTint = Color(0xFFF3EFE6);
  static const Color ink = Color(0xFF111111);
  static const Color inkMuted = Color(0xFF52525B);

  // Vibrant Pop Accents (matching reference aesthetic)
  static const Color popYellow = Color(0xFFFFD426);
  static const Color popGreen = Color(0xFF28C745);
  static const Color popLime = Color(0xFFA7E92F);
  static const Color popPink = Color(0xFFFF5C8D);
  static const Color popPurple = Color(0xFF8C7BFF);
  static const Color popPeach = Color(0xFFFFE082);
  static const Color popSky = Color(0xFF38BDF8);
  static const Color popGray = Color(0xFF9CA3AF);

  // Semantic aliases (preserved for compatibility across widgets)
  static const Color bgDark = canvas;
  static const Color surfaceDark = card;
  static const Color surfaceElevatedDark = surfaceTint;
  static const Color borderDark = ink;

  static const Color accent = popYellow;
  static const Color accentSoft = ink;
  static const Color textPrimaryDark = ink;
  static const Color textSecondaryDark = inkMuted;

  static const Color emergencyRed = popPink;
  static const Color successGreen = popGreen;
  static const Color infoBlue = popPurple;
  static const Color warningAmber = popPeach;
}

class AppTheme {
  static ThemeData get lightTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: WakeQuestColors.popYellow,
      brightness: Brightness.light,
      primary: WakeQuestColors.ink,
      onPrimary: Colors.white,
      secondary: WakeQuestColors.popYellow,
      onSecondary: WakeQuestColors.ink,
      surface: WakeQuestColors.card,
      onSurface: WakeQuestColors.ink,
      error: WakeQuestColors.popPink,
      onError: WakeQuestColors.ink,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: WakeQuestColors.canvas,
      appBarTheme: const AppBarTheme(
        backgroundColor: WakeQuestColors.canvas,
        foregroundColor: WakeQuestColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: WakeQuestColors.ink),
        titleTextStyle: TextStyle(
          color: WakeQuestColors.ink,
          fontSize: 20,
          fontWeight: FontWeight.w900,
          letterSpacing: -0.5,
        ),
      ),
      cardTheme: CardThemeData(
        color: WakeQuestColors.card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: WakeQuestColors.ink, width: 2),
        ),
        margin: EdgeInsets.zero,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: WakeQuestColors.card,
        selectedColor: WakeQuestColors.popYellow,
        side: const BorderSide(color: WakeQuestColors.ink, width: 1.8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        checkmarkColor: WakeQuestColors.ink,
        labelStyle: const TextStyle(
          color: WakeQuestColors.ink,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
        secondaryLabelStyle: const TextStyle(
          color: WakeQuestColors.ink,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return WakeQuestColors.card;
          }
          return WakeQuestColors.ink;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return WakeQuestColors.popGreen;
          }
          return WakeQuestColors.surfaceTint;
        }),
        trackOutlineColor: WidgetStateProperty.all(WakeQuestColors.ink),
        trackOutlineWidth: WidgetStateProperty.all(2),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: WakeQuestColors.popYellow,
          foregroundColor: WakeQuestColors.ink,
          disabledBackgroundColor: WakeQuestColors.surfaceTint,
          disabledForegroundColor: WakeQuestColors.inkMuted,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: WakeQuestColors.ink, width: 2),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.2,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: WakeQuestColors.card,
          foregroundColor: WakeQuestColors.ink,
          side: const BorderSide(color: WakeQuestColors.ink, width: 2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: WakeQuestColors.ink,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: WakeQuestColors.popYellow,
        inactiveTrackColor: WakeQuestColors.surfaceTint,
        thumbColor: WakeQuestColors.ink,
        overlayColor: WakeQuestColors.popYellow.withValues(alpha: 0.25),
        valueIndicatorColor: WakeQuestColors.ink,
        valueIndicatorTextStyle: const TextStyle(
          color: WakeQuestColors.card,
          fontWeight: FontWeight.w700,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: WakeQuestColors.ink,
        contentTextStyle: const TextStyle(
          color: WakeQuestColors.card,
          fontWeight: FontWeight.w600,
        ),
        actionTextColor: WakeQuestColors.popYellow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: WakeQuestColors.ink, width: 2),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: WakeQuestColors.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: WakeQuestColors.ink, width: 2.2),
        ),
        titleTextStyle: const TextStyle(
          color: WakeQuestColors.ink,
          fontSize: 18,
          fontWeight: FontWeight.w900,
        ),
        contentTextStyle: const TextStyle(
          color: WakeQuestColors.inkMuted,
          fontSize: 13.5,
          height: 1.4,
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: WakeQuestColors.popYellow,
        foregroundColor: WakeQuestColors.ink,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
          side: BorderSide(color: WakeQuestColors.ink, width: 2.2),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0xFFE4E0D5),
        thickness: 1.5,
      ),
    );
  }

  static ThemeMode resolveThemeMode(String rawMode) {
    switch (rawMode.toUpperCase()) {
      case 'DARK':
        return ThemeMode.dark;
      case 'SYSTEM':
        return ThemeMode.system;
      case 'LIGHT':
      default:
        return ThemeMode.light;
    }
  }

  static ThemeData get darkTheme {
    const darkCanvas = Color(0xFF141418);
    const darkCard = Color(0xFF1F1F26);
    const darkBorder = Color(0xFFF4F1EA);

    final colorScheme = ColorScheme.fromSeed(
      seedColor: WakeQuestColors.popYellow,
      brightness: Brightness.dark,
      primary: WakeQuestColors.popYellow,
      onPrimary: WakeQuestColors.ink,
      secondary: WakeQuestColors.popPurple,
      onSecondary: WakeQuestColors.ink,
      surface: darkCard,
      onSurface: Colors.white,
      error: WakeQuestColors.popPink,
      onError: WakeQuestColors.ink,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: darkCanvas,
      appBarTheme: const AppBarTheme(
        backgroundColor: darkCanvas,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: Colors.white),
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w900,
          letterSpacing: -0.5,
        ),
      ),
      cardTheme: CardThemeData(
        color: darkCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: darkBorder, width: 2),
        ),
        margin: EdgeInsets.zero,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: WakeQuestColors.popYellow,
          foregroundColor: WakeQuestColors.ink,
          disabledBackgroundColor: const Color(0xFF2B2B35),
          disabledForegroundColor: const Color(0xFF9A9AA8),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: darkBorder, width: 2),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.2,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: darkCard,
          foregroundColor: Colors.white,
          side: const BorderSide(color: darkBorder, width: 2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: WakeQuestColors.popYellow,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: darkCard,
        selectedColor: WakeQuestColors.popYellow,
        side: const BorderSide(color: darkBorder, width: 1.8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        checkmarkColor: WakeQuestColors.ink,
        labelStyle: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
        secondaryLabelStyle: const TextStyle(
          color: WakeQuestColors.ink,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return WakeQuestColors.card;
          }
          return darkBorder;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return WakeQuestColors.popGreen;
          }
          return const Color(0xFF2B2B35);
        }),
        trackOutlineColor: WidgetStateProperty.all(darkBorder),
        trackOutlineWidth: WidgetStateProperty.all(2),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: WakeQuestColors.popYellow,
        inactiveTrackColor: const Color(0xFF2B2B35),
        thumbColor: darkBorder,
        overlayColor: WakeQuestColors.popYellow.withValues(alpha: 0.25),
        valueIndicatorColor: WakeQuestColors.popYellow,
        valueIndicatorTextStyle: const TextStyle(
          color: WakeQuestColors.ink,
          fontWeight: FontWeight.w700,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: darkCard,
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
        actionTextColor: WakeQuestColors.popYellow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: darkBorder, width: 2),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: darkCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: darkBorder, width: 2.2),
        ),
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w900,
        ),
        contentTextStyle: const TextStyle(
          color: Color(0xFFC6C6D2),
          fontSize: 13.5,
          height: 1.4,
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: WakeQuestColors.popYellow,
        foregroundColor: WakeQuestColors.ink,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
          side: BorderSide(color: darkBorder, width: 2.2),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0xFF323240),
        thickness: 1.5,
      ),
    );
  }
}
