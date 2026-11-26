import 'dart:math';

import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/models/app_settings.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/alarm_media_validator.dart';

/// Resolved, safe runtime configuration loaded when an alarm triggers.
class AlarmRuntimeSettings {
  const AlarmRuntimeSettings({
    required this.alarm,
    required this.appSettings,
    required this.effectiveSoundSource,
    required this.effectiveSoundUri,
    required this.effectiveVibrationPattern,
    required this.effectiveVolumeStart,
    required this.effectiveVolumeMax,
    required this.gentleWakeEnabled,
    required this.snoozeDurationMin,
    required this.snoozeMax,
    required this.wakeUpCheckDelayMin,
    required this.orderedChallenges,
    this.mediaFallbackUsed = false,
    this.warnings = const <String>[],
    this.emergencyStopAllowed = true,
  });

  final Alarm alarm;
  final AppSettings appSettings;
  final String effectiveSoundSource;
  final String effectiveSoundUri;
  final String effectiveVibrationPattern;
  final int effectiveVolumeStart;
  final int effectiveVolumeMax;
  final bool gentleWakeEnabled;
  final int snoozeDurationMin;
  final int snoozeMax;
  final int wakeUpCheckDelayMin;
  final List<AlarmChallengeConfig> orderedChallenges;
  final bool mediaFallbackUsed;
  final List<String> warnings;
  final bool emergencyStopAllowed;
}

/// Reads global `app_settings` and resolves per-alarm runtime settings safely
/// (enforcing global safe volume ceiling, media fallback, and ordered challenges).
class AlarmSettingsService {
  const AlarmSettingsService({
    required this.database,
    required this.alarmRepository,
    this.mediaValidator = const AlarmMediaValidator(),
  });

  final WakeQuestDatabase database;
  final SqliteAlarmRepository alarmRepository;
  final AlarmMediaValidator mediaValidator;

  Future<AppSettings> readAppSettings() async {
    final db = await database.open();
    final rows = await db.query(DbTables.appSettings, limit: 1);
    if (rows.isEmpty) {
      final defaults = AppSettings.defaults();
      final id = await db.insert(DbTables.appSettings, defaults.toDbMap());
      return defaults.copyWith(id: id);
    }
    return AppSettings.fromDbMap(rows.first);
  }

  Future<AppSettings> saveAppSettings(AppSettings settings) async {
    final db = await database.open();
    final now = DateTime.now();
    final normalized = settings.copyWith(
      defaultSnoozeMinutes: settings.defaultSnoozeMinutes.clamp(1, 60),
      maxSnoozeCount: settings.maxSnoozeCount.clamp(0, 10),
      safeVolumeLimit: settings.safeVolumeLimit.clamp(20, 100),
      updatedAt: now,
    );

    final rows = await db.query(DbTables.appSettings, columns: ['id'], limit: 1);
    if (rows.isEmpty) {
      final id = await db.insert(DbTables.appSettings, normalized.toDbMap());
      return normalized.copyWith(id: id);
    }

    final existingId = rows.first['id'] as int;
    await db.update(
      DbTables.appSettings,
      normalized.toDbMap(),
      where: 'id = ?',
      whereArgs: [existingId],
    );
    return normalized.copyWith(id: existingId);
  }

  /// Loads complete runtime configuration for [alarmId], applying global
  /// safe volume cap and local audio fallback validation.
  Future<AlarmRuntimeSettings?> loadAlarmRuntimeSettings(int alarmId) async {
    final alarm = await alarmRepository.fetchAlarmById(alarmId);
    if (alarm == null) return null;

    final settings = await readAppSettings();
    final media = await mediaValidator.validateAndResolve(
      soundSource: alarm.soundSource,
      soundUri: alarm.soundUri,
      vibrationPattern: alarm.vibrationPattern,
    );

    final warnings = <String>[...media.warnings];
    final safeMax = min(alarm.volumeMax.clamp(10, 100), settings.safeVolumeLimit);
    final safeStart = min(alarm.volumeStart.clamp(5, 100), safeMax);
    if (alarm.volumeMax > settings.safeVolumeLimit) {
      warnings.add(
        'Volume alarm dibatasi ke batas aman global (${settings.safeVolumeLimit}%).',
      );
    }

    final sortedChallenges = List<AlarmChallengeConfig>.from(alarm.challenges)
      ..sort((a, b) => a.sequenceOrder.compareTo(b.sequenceOrder));

    return AlarmRuntimeSettings(
      alarm: alarm,
      appSettings: settings,
      effectiveSoundSource: media.soundSource,
      effectiveSoundUri: media.soundUri,
      effectiveVibrationPattern: media.vibrationPattern,
      effectiveVolumeStart: safeStart,
      effectiveVolumeMax: safeMax,
      gentleWakeEnabled: alarm.gentleWakeEnabled,
      snoozeDurationMin:
          alarm.snoozeDurationMin > 0 ? alarm.snoozeDurationMin : settings.defaultSnoozeMinutes,
      snoozeMax: alarm.snoozeMax.clamp(0, 10),
      wakeUpCheckDelayMin: alarm.wakeupCheckDelayMin.clamp(0, 30),
      orderedChallenges: List<AlarmChallengeConfig>.unmodifiable(sortedChallenges),
      mediaFallbackUsed: media.usedFallbackSound,
      warnings: List<String>.unmodifiable(warnings),
      emergencyStopAllowed: true,
    );
  }
}
