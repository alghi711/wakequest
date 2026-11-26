import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/alarm_media_validator.dart';
import 'package:wakequest/core/services/alarm_settings_service.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  group('AlarmSettingsService', () {
    test(
        'reads & updates app_settings and resolves safe volume cap + audio fallback for alarm',
        () async {
      final wakeDb = WakeQuestDatabase(
        factory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      final alarmRepo = SqliteAlarmRepository(database: wakeDb);
      await alarmRepo.initialize();

      final service = AlarmSettingsService(
        database: wakeDb,
        alarmRepository: alarmRepo,
        mediaValidator: AlarmMediaValidator(fileExistsChecker: (_) async => false),
      );

      // Default seeded settings
      final initial = await service.readAppSettings();
      expect(initial.safeVolumeLimit, 80);
      expect(initial.defaultSnoozeMinutes, 5);
      expect(initial.maxSnoozeCount, 3);

      // Lower global safe volume ceiling to 70%
      final updated = await service.saveAppSettings(
        initial.copyWith(safeVolumeLimit: 70),
      );
      expect(updated.safeVolumeLimit, 70);

      final now = DateTime(2026, 11, 26, 6, 0, 0);
      final alarm = await alarmRepo.createAlarmAsync(
        Alarm(
          id: 0,
          label: 'Alarm Pagi',
          hour: 6,
          minute: 0,
          soundSource: 'FILE',
          soundUri: '/storage/emulated/0/Music/deleted_song.mp3',
          vibrationPattern: 'STRONG',
          volumeStart: 75,
          volumeMax: 95,
          challenges: const [
            AlarmChallengeConfig(
              id: 0,
              type: ChallengeType.math,
              difficulty: ChallengeDifficulty.medium,
              sequenceOrder: 1,
            ),
            AlarmChallengeConfig(
              id: 0,
              type: ChallengeType.typing,
              difficulty: ChallengeDifficulty.easy,
              sequenceOrder: 2,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      );

      final runtime = await service.loadAlarmRuntimeSettings(alarm.id);
      expect(runtime, isNotNull);
      expect(runtime!.effectiveVolumeMax, 70);
      expect(runtime.effectiveVolumeStart, 70);
      expect(runtime.effectiveSoundSource, 'BUNDLED');
      expect(runtime.effectiveSoundUri, 'sunrise_chime');
      expect(runtime.mediaFallbackUsed, isTrue);
      expect(runtime.emergencyStopAllowed, isTrue);
      expect(runtime.orderedChallenges.first.type, ChallengeType.math);
      expect(runtime.orderedChallenges.last.type, ChallengeType.typing);
      expect(runtime.warnings.length, greaterThanOrEqualTo(2));

      expect(await service.loadAlarmRuntimeSettings(99999), isNull);

      await wakeDb.close();
    });
  });
}
