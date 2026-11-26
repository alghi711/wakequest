import 'package:material_ui/material_ui.dart';

class WakeQuestColors {
  static const Color bgDark = Color(0xFF0B1120);
  static const Color surfaceDark = Color(0xFF151F32);
  static const Color surfaceElevatedDark = Color(0xFF1E293B);
  static const Color borderDark = Color(0xFF283548);

  static const Color accent = Color(0xFFFF7A3D);
  static const Color accentSoft = Color(0xFFFFB347);
  static const Color textPrimaryDark = Color(0xFFF8FAFC);
  static const Color textSecondaryDark = Color(0xFF94A3B8);

  static const Color emergencyRed = Color(0xFFEF4444);
  static const Color successGreen = Color(0xFF22C55E);
  static const Color infoBlue = Color(0xFF38BDF8);
  static const Color warningAmber = Color(0xFFF59E0B);
}

class AppTheme {
  static ThemeData get darkTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: WakeQuestColors.accent,
      brightness: Brightness.dark,
      primary: WakeQuestColors.accent,
      onPrimary: Colors.white,
      secondary: WakeQuestColors.accentSoft,
      surface: WakeQuestColors.surfaceDark,
      onSurface: WakeQuestColors.textPrimaryDark,
      error: WakeQuestColors.emergencyRed,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: WakeQuestColors.bgDark,
      appBarTheme: const AppBarTheme(
        backgroundColor: WakeQuestColors.bgDark,
        foregroundColor: WakeQuestColors.textPrimaryDark,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: WakeQuestColors.surfaceDark,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: WakeQuestColors.borderDark, width: 1),
        ),
        margin: EdgeInsets.zero,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: WakeQuestColors.surfaceElevatedDark,
        selectedColor: WakeQuestColors.accent.withValues(alpha: 0.2),
        side: const BorderSide(color: WakeQuestColors.borderDark),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        labelStyle: const TextStyle(
          color: WakeQuestColors.textPrimaryDark,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.white;
          }
          return WakeQuestColors.textSecondaryDark;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return WakeQuestColors.accent;
          }
          return WakeQuestColors.surfaceElevatedDark;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.transparent;
          }
          return WakeQuestColors.borderDark;
        }),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: WakeQuestColors.accent,
        foregroundColor: Colors.white,
        elevation: 4,
      ),
      dividerTheme: const DividerThemeData(
        color: WakeQuestColors.borderDark,
        thickness: 1,
      ),
    );
  }
}
