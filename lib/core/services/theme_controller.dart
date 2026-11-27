import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/services/preferences_service.dart';

/// Global reactive theme controller backed by persisted [PreferencesService]
/// (`app_settings.theme_mode` in local SQLite, with in-memory fallback on web).
class ThemeController extends ChangeNotifier {
  ThemeController({required this.preferencesService})
      : _rawMode = _normalize(preferencesService.current.themeMode) {
    preferencesService.addListener(_syncFromPreferences);
  }

  final PreferencesService preferencesService;
  String _rawMode;

  String get rawThemeMode => _rawMode;
  ThemeMode get themeMode => AppTheme.resolveThemeMode(_rawMode);
  ThemeData get lightTheme => AppTheme.lightTheme;
  ThemeData get darkTheme => AppTheme.darkTheme;

  bool isDarkEffective(Brightness platformBrightness) {
    switch (themeMode) {
      case ThemeMode.dark:
        return true;
      case ThemeMode.light:
        return false;
      case ThemeMode.system:
        return platformBrightness == Brightness.dark;
    }
  }

  /// Ensures persisted preferences are loaded from SQLite and syncs theme state.
  Future<ThemeMode> initialize() async {
    if (!preferencesService.initialized) {
      await preferencesService.load();
    }
    _syncFromPreferences();
    return themeMode;
  }

  Future<ThemeMode> setThemeMode(String rawMode) async {
    final normalized = _normalize(rawMode);
    await preferencesService.setThemeMode(normalized);
    _syncFromPreferences();
    return themeMode;
  }

  Future<ThemeMode> setFlutterThemeMode(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.dark:
        return setThemeMode('DARK');
      case ThemeMode.system:
        return setThemeMode('SYSTEM');
      case ThemeMode.light:
        return setThemeMode('LIGHT');
    }
  }

  Future<ThemeMode> cycleThemeMode() {
    switch (_rawMode) {
      case 'LIGHT':
        return setThemeMode('DARK');
      case 'DARK':
        return setThemeMode('SYSTEM');
      case 'SYSTEM':
      default:
        return setThemeMode('LIGHT');
    }
  }

  void _syncFromPreferences() {
    final next = _normalize(preferencesService.current.themeMode);
    if (next != _rawMode) {
      _rawMode = next;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    preferencesService.removeListener(_syncFromPreferences);
    super.dispose();
  }

  static String _normalize(String raw) {
    switch (raw.toUpperCase()) {
      case 'DARK':
        return 'DARK';
      case 'SYSTEM':
        return 'SYSTEM';
      case 'LIGHT':
      default:
        return 'LIGHT';
    }
  }
}
