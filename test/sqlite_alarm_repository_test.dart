import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/models/alarm_targets.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/alarm_scheduler_port.dart';

class _RecordingScheduler implements AlarmSchedulerPort {
  final List<int> scheduledIds = <int>[];
  final List<int> cancelledIds = <int>[];

  @override
  Future<ScheduleResult> scheduleAlarm(Alarm alarm) async {
    scheduledIds.add(alarm.id);
    return ScheduleResult(
      scheduled: true,
      exact: true,
      triggerAt: alarm.nextTriggerDateTime(),
    );
  }

  @override
  Future<ScheduleResult> scheduleAt(Alarm alarm, DateTime triggerAt) async {
    scheduledIds.add(alarm.id);
    return ScheduleResult(
      scheduled: true,
      exact: true,
      triggerAt: triggerAt,
    );
  }

  @override
  Future<void> cancelAlarm(int alarmId) async {
    cancelledIds.add(alarmId);
  }

  @override
  Future<bool> stopActiveAlarm(int alarmId, {bool emergency = false}) async {
    return true;
  }

  @override
  Future<void> rescheduleAll(List<Alarm> enabledAlarms) async {
    for (final alarm in enabledAlarms) {
      scheduledIds.add(alarm.id);
    }
  }
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  group('SqliteAlarmRepository list & next alarm queries', () {
    late WakeQuestDatabase wakeDb;
    late SqliteAlarmRepository repository;

    setUp(() async {
      wakeDb = WakeQuestDatabase(
        factory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      repository = SqliteAlarmRepository(database: wakeDb);
      await repository.initialize();
    });

    tearDown(() async {
      await wakeDb.close();
    });

    test('persists alarms with ordered challenges and returns sorted list + next active alarm',
        () async {
      final ref = DateTime(2026, 11, 26, 6, 0); // Thursday 06:00

      await repository.createAlarmAsync(
        Alarm(
          id: 0,
          label: 'Kerja',
          hour: 7,
          minute: 30,
          daysOfWeek: const [1, 2, 3, 4, 5],
          repeatEnabled: true,
          enabled: true,
          challenges: const [
            AlarmChallengeConfig(
              id: 0,
              type: ChallengeType.typing,
              difficulty: ChallengeDifficulty.hard,
              sequenceOrder: 1,
            ),
            AlarmChallengeConfig(
              id: 0,
              type: ChallengeType.math,
              difficulty: ChallengeDifficulty.easy,
              sequenceOrder: 2,
            ),
          ],
          createdAt: ref,
          updatedAt: ref,
        ),
      );

      await repository.createAlarmAsync(
        Alarm(
          id: 0,
          label: 'Subuh Nonaktif',
          hour: 5,
          minute: 0,
          enabled: false,
          createdAt: ref,
          updatedAt: ref,
        ),
      );

      await repository.createAlarmAsync(
        Alarm(
          id: 0,
          label: 'Olahraga',
          hour: 6,
          minute: 45,
          enabled: true,
          createdAt: ref,
          updatedAt: ref,
        ),
      );

      // Fresh repository instance sharing the same DB confirms real SQLite persistence
      final freshRepo = SqliteAlarmRepository(database: wakeDb);
      final list = await freshRepo.fetchAllAlarms();

      expect(list.length, 3);
      expect(list.map((a) => a.formattedTime).toList(), ['05:00', '06:45', '07:30']);
      expect(list[2].challenges.length, 2);
      expect(list[2].challenges[0].type, ChallengeType.typing);
      expect(list[2].challenges[0].difficulty, ChallengeDifficulty.hard);
      expect(list[2].challenges[1].type, ChallengeType.math);

      final next = await freshRepo.fetchNextActiveAlarm(ref);
      expect(next?.label, 'Olahraga');
      expect(next?.formattedTime, '06:45');

      // Toggle Olahraga off -> next becomes Kerja (07:30)
      await freshRepo.toggleAlarmAsync(next!.id, false);
      final nextAfterToggle = await freshRepo.fetchNextActiveAlarm(ref);
      expect(nextAfterToggle?.label, 'Kerja');
    });

    test('deletes and restores alarm cleanly in SQLite', () async {
      final now = DateTime(2026, 11, 26, 8, 0);
      final created = await repository.createAlarmAsync(
        Alarm(
          id: 0,
          label: 'Sementara',
          hour: 9,
          minute: 15,
          enabled: true,
          createdAt: now,
          updatedAt: now,
        ),
      );

      await repository.deleteAlarmAsync(created.id);
      expect(await repository.fetchAllAlarms(), isEmpty);

      await repository.restoreAlarmAsync(created);
      final restored = await repository.fetchAllAlarms();
      expect(restored.length, 1);
      expect(restored.first.id, created.id);
      expect(restored.first.label, 'Sementara');
    });

    test(
        'toggle & delete coordinate with AlarmSchedulerPort and preserve alarm_logs',
        () async {
      final scheduler = _RecordingScheduler();
      final wiredRepo = SqliteAlarmRepository(
        database: wakeDb,
        scheduler: scheduler,
      );
      await wiredRepo.initialize();

      final now = DateTime(2026, 11, 26, 6, 0);
      final created = await wiredRepo.createAlarmAsync(
        Alarm(
          id: 0,
          label: 'Alarm Penting',
          hour: 6,
          minute: 30,
          enabled: true,
          challenges: const [
            AlarmChallengeConfig(
              id: 0,
              type: ChallengeType.math,
              difficulty: ChallengeDifficulty.medium,
              sequenceOrder: 1,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      );

      expect(scheduler.scheduledIds, [created.id]);

      // Insert an alarm_log linked to this alarm to verify ON DELETE SET NULL
      final db = await wakeDb.open();
      await db.insert(DbTables.alarmLogs, {
        'alarm_id': created.id,
        'scheduled_at': now.toIso8601String(),
        'final_status': 'DISMISSED',
        'created_at': now.toIso8601String(),
      });

      // Toggle OFF -> cancels schedule
      final toggledOff = await wiredRepo.toggleAlarmAsync(created.id, false);
      expect(toggledOff?.enabled, isFalse);
      expect(scheduler.cancelledIds, [created.id]);

      // Toggle ON -> schedules again
      final toggledOn = await wiredRepo.toggleAlarmAsync(created.id, true);
      expect(toggledOn?.enabled, isTrue);
      expect(scheduler.scheduledIds, [created.id, created.id]);

      // Toggle missing ID returns null
      expect(await wiredRepo.toggleAlarmAsync(9999, true), isNull);

      // Delete removes alarm + challenges, cancels schedule, keeps log with NULL alarm_id
      expect(await wiredRepo.deleteAlarmAsync(created.id), isTrue);
      expect(await wiredRepo.deleteAlarmAsync(created.id), isFalse);
      expect(scheduler.cancelledIds, [created.id, created.id]);

      final logs = await db.query(DbTables.alarmLogs);
      expect(logs.length, 1);
      expect(logs.first['alarm_id'], isNull);

      final orphanChallenges = await db.query(DbTables.alarmChallenges);
      expect(orphanChallenges, isEmpty);
    });

    test('round-trips full alarm with challenges, QR targets, and photo targets via fetchAlarmById & saveAlarmAsync',
        () async {
      final now = DateTime(2026, 11, 26, 7, 0);
      final saved = await repository.saveAlarmAsync(
        Alarm(
          id: 0,
          label: 'Alarm Lengkap',
          hour: 6,
          minute: 15,
          daysOfWeek: const [1, 3, 5],
          repeatEnabled: true,
          enabled: true,
          soundSource: 'FILE',
          soundUri: '/storage/emulated/0/Music/pagi.mp3',
          vibrationPattern: 'HEARTBEAT',
          gentleWakeEnabled: true,
          volumeStart: 15,
          volumeMax: 85,
          snoozeDurationMin: 10,
          snoozeMax: 2,
          wakeupCheckDelayMin: 5,
          challenges: const [
            AlarmChallengeConfig(
              id: 0,
              type: ChallengeType.qr,
              sequenceOrder: 1,
            ),
            AlarmChallengeConfig(
              id: 0,
              type: ChallengeType.photo,
              sequenceOrder: 2,
            ),
          ],
          qrTargets: [
            QrTargetConfig(
              alarmId: 0,
              qrValue: 'WQ-KITCHEN-QR',
              label: 'QR Dapur',
              createdAt: now,
            ),
          ],
          photoTargets: [
            PhotoTargetConfig(
              alarmId: 0,
              targetLabel: 'Mug',
              confidenceThreshold: 0.72,
              createdAt: now,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      );

      final loaded = await repository.fetchAlarmById(saved.id);
      expect(loaded, isNotNull);
      expect(loaded!.soundUri, '/storage/emulated/0/Music/pagi.mp3');
      expect(loaded.vibrationPattern, 'HEARTBEAT');
      expect(loaded.challenges.map((c) => c.type).toList(), [
        ChallengeType.qr,
        ChallengeType.photo,
      ]);
      expect(loaded.qrTargets.single.qrValue, 'WQ-KITCHEN-QR');
      expect(loaded.photoTargets.single.targetLabel, 'Mug');

      // Update alarm replacing targets & challenges
      final updated = await repository.saveAlarmAsync(
        loaded.copyWith(
          label: 'Alarm Diperbarui',
          qrTargets: const [],
          photoTargets: const [],
        ),
      );
      final reloaded = await repository.fetchAlarmById(updated.id);
      expect(reloaded!.label, 'Alarm Diperbarui');
      expect(reloaded.qrTargets, isEmpty);
      expect(reloaded.photoTargets, isEmpty);
    });
  });
}
