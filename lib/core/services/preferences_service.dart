import 'package:flutter/foundation.dart';
import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/app_settings.dart';

/// Default alarm creation parameters derived from global [AppSettings].
class DefaultAlarmPreferences {
  const DefaultAlarmPreferences({
    required this.snoozeDurationMin,
    required this.snoozeMax,
    required this.gentleWakeEnabled,
    required this.volumeMax,
  });

  final int snoozeDurationMin;
  final int snoozeMax;
  final bool gentleWakeEnabled;
  final int volumeMax;
}

/// Reactive offline-first service & [ChangeNotifier] managing global
/// `app_settings` preferences (snooze defaults, Gentle Wake, safe volume limit,
/// theme mode, and permission guide progress).
///
/// Works backed by SQLite ([WakeQuestDatabase]) on Android/desktop, or purely
/// in-memory when [database] is omitted (e.g., Web preview & unit tests).
class PreferencesService extends ChangeNotifier {
  PreferencesService({
    this.database,
    AppSettings? initialSettings,
    DateTime Function()? clock,
  })  : _clock = clock ?? DateTime.now,
        _current = initialSettings ?? AppSettings.defaults();

  final WakeQuestDatabase? database;
  final DateTime Function() _clock;

  AppSettings _current;
  bool _initialized = false;

  AppSettings get current => _current;
  bool get initialized => _initialized;
  bool get isInMemoryOnly => database == null;

  DefaultAlarmPreferences get alarmDefaults => DefaultAlarmPreferences(
        snoozeDurationMin: _current.defaultSnoozeMinutes,
        snoozeMax: _current.maxSnoozeCount,
        gentleWakeEnabled: _current.gentleWakeEnabled,
        volumeMax: _current.safeVolumeLimit,
      );

  /// Loads persisted settings from SQLite `app_settings` (seeding safe defaults
  /// if no row exists yet) and notifies all listeners.
  Future<AppSettings> load() async {
    final activeDb = database;
    if (activeDb == null) {
      _initialized = true;
      notifyListeners();
      return _current;
    }

    final db = await activeDb.open();
    final rows = await db.query(DbTables.appSettings, limit: 1);
    if (rows.isEmpty) {
      final defaults = AppSettings.defaults(_clock());
      final id = await db.insert(DbTables.appSettings, defaults.toDbMap());
      _current = defaults.copyWith(id: id);
    } else {
      _current = AppSettings.fromDbMap(rows.first);
    }

    _initialized = true;
    notifyListeners();
    return _current;
  }

  /// Normalizes, persists, and broadcasts an updated [AppSettings] object.
  Future<AppSettings> save(AppSettings next) async {
    final now = _clock();
    final normalized = next.copyWith(
      id: _current.id,
      defaultSnoozeMinutes: next.defaultSnoozeMinutes.clamp(1, 60),
      maxSnoozeCount: next.maxSnoozeCount.clamp(0, 10),
      safeVolumeLimit: next.safeVolumeLimit.clamp(20, 100),
      themeMode: _sanitizeThemeMode(next.themeMode),
      permissionGuideStep: next.permissionGuideStep.clamp(0, 6),
      updatedAt: now,
    );

    final activeDb = database;
    if (activeDb != null) {
      final db = await activeDb.open();
      final existing = await db.query(
        DbTables.appSettings,
        columns: ['id'],
        limit: 1,
      );
      if (existing.isEmpty) {
        final id = await db.insert(DbTables.appSettings, normalized.toDbMap());
        _current = normalized.copyWith(id: id);
      } else {
        final id = existing.first['id'] as int;
        await db.update(
          DbTables.appSettings,
          normalized.toDbMap(),
          where: 'id = ?',
          whereArgs: [id],
        );
        _current = normalized.copyWith(id: id);
      }
    } else {
      _current = normalized;
    }

    _initialized = true;
    notifyListeners();
    return _current;
  }

  Future<AppSettings> setThemeMode(String themeMode) {
    return save(_current.copyWith(themeMode: _sanitizeThemeMode(themeMode)));
  }

  Future<AppSettings> setSnoozeDefaults({
    int? defaultSnoozeMinutes,
    int? maxSnoozeCount,
  }) {
    return save(
      _current.copyWith(
        defaultSnoozeMinutes:
            defaultSnoozeMinutes ?? _current.defaultSnoozeMinutes,
        maxSnoozeCount: maxSnoozeCount ?? _current.maxSnoozeCount,
      ),
    );
  }

  Future<AppSettings> setVolumeDefaults({
    bool? gentleWakeEnabled,
    int? safeVolumeLimit,
  }) {
    return save(
      _current.copyWith(
        gentleWakeEnabled: gentleWakeEnabled ?? _current.gentleWakeEnabled,
        safeVolumeLimit: safeVolumeLimit ?? _current.safeVolumeLimit,
      ),
    );
  }

  Future<AppSettings> updatePermissionGuideProgress({
    required int step,
    bool? completed,
  }) {
    final now = _clock();
    final isDone = completed ?? _current.permissionGuideCompleted;
    return save(
      _current.copyWith(
        permissionGuideStep: step.clamp(0, 6),
        permissionGuideCompleted: isDone,
        permissionGuideCompletedAt:
            isDone ? (_current.permissionGuideCompletedAt ?? now) : null,
        onboardingCompleted: isDone ? true : _current.onboardingCompleted,
      ),
    );
  }

  Future<AppSettings> recordPermissionAudit() {
    return save(_current.copyWith(lastPermissionAuditAt: _clock()));
  }

  Future<AppSettings> setMediaPermissionAcknowledged({
    bool? camera,
    bool? audioStorage,
  }) {
    return save(
      _current.copyWith(
        cameraPermissionAcknowledged:
            camera ?? _current.cameraPermissionAcknowledged,
        audioStoragePermissionAcknowledged:
            audioStorage ?? _current.audioStoragePermissionAcknowledged,
      ),
    );
  }

  /// Restores user-facing alarm & appearance preferences back to factory
  /// safe defaults while optionally preserving permission guide completion.
  Future<AppSettings> resetToDefaults({
    bool resetPermissionGuide = false,
  }) {
    final defaults = AppSettings.defaults(_clock());
    return save(
      _current.copyWith(
        defaultSnoozeMinutes: defaults.defaultSnoozeMinutes,
        maxSnoozeCount: defaults.maxSnoozeCount,
        gentleWakeEnabled: defaults.gentleWakeEnabled,
        safeVolumeLimit: defaults.safeVolumeLimit,
        themeMode: defaults.themeMode,
        permissionGuideCompleted:
            resetPermissionGuide ? false : _current.permissionGuideCompleted,
        permissionGuideStep:
            resetPermissionGuide ? 0 : _current.permissionGuideStep,
      ),
    );
  }

  static String _sanitizeThemeMode(String raw) {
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
