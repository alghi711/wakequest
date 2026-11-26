import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/alarm_scheduler_port.dart';
import 'package:wakequest/core/services/alarm_service.dart';

class _StubScheduler implements AlarmSchedulerPort {
  _StubScheduler({this.exact = true});
  final bool exact;

  @override
  Future<ScheduleResult> scheduleAlarm(Alarm alarm) async {
    return ScheduleResult(
      scheduled: alarm.enabled,
      exact: exact,
      triggerAt: alarm.nextTriggerDateTime(),
      fallbackReason: exact ? null : 'EXACT_ALARM_PERMISSION_DENIED',
    );
  }

  @override
  Future<ScheduleResult> scheduleAt(Alarm alarm, DateTime triggerAt) async {
    return ScheduleResult(
      scheduled: alarm.enabled,
      exact: exact,
      triggerAt: triggerAt,
      fallbackReason: exact ? null : 'EXACT_ALARM_PERMISSION_DENIED',
    );
  }

  @override
  Future<void> cancelAlarm(int alarmId) async {}

  @override
  Future<bool> stopActiveAlarm(int alarmId, {bool emergency = false}) async {
    return true;
  }

  @override
  Future<void> rescheduleAll(List<Alarm> enabledAlarms) async {}
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  group('AlarmService save, load, validation & normalization', () {
    late WakeQuestDatabase wakeDb;
    late SqliteAlarmRepository repository;
    late AlarmService service;

    setUp(() async {
      wakeDb = WakeQuestDatabase(
        factory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      final scheduler = _StubScheduler(exact: true);
      repository = SqliteAlarmRepository(
        database: wakeDb,
        scheduler: scheduler,
      );
      await repository.initialize();
      service = AlarmService(repository: repository, scheduler: scheduler);
    });

    tearDown(() async {
      await wakeDb.close();
    });

    test('rejects invalid alarms before touching SQLite', () async {
      final now = DateTime.now();

      await expectLater(
        () => service.saveAlarm(
          Alarm(
            id: 0,
            label: 'Bad Repeat',
            hour: 6,
            minute: 0,
            repeatEnabled: true,
            daysOfWeek: const [],
            createdAt: now,
            updatedAt: now,
          ),
        ),
        throwsA(isA<AlarmValidationException>()),
      );

      await expectLater(
        () => service.saveAlarm(
          Alarm(
            id: 0,
            label: 'Bad Volume',
            hour: 6,
            minute: 0,
            volumeStart: 90,
            volumeMax: 50,
            createdAt: now,
            updatedAt: now,
          ),
        ),
        throwsA(isA<AlarmValidationException>()),
      );

      expect(await service.loadAllAlarms(), isEmpty);
    });

    test('normalizes days, sequenceOrder, missing custom audio fallback, and loads back',
        () async {
      final now = DateTime.now();
      final outcome = await service.saveAlarm(
        Alarm(
          id: 0,
          label: '  Bangun Pagi  ',
          hour: 5,
          minute: 45,
          daysOfWeek: const [5, 1, 3, 1],
          repeatEnabled: true,
          enabled: true,
          soundSource: 'FILE',
          soundUri: '   ',
          challenges: const [
            AlarmChallengeConfig(
              id: 0,
              type: ChallengeType.math,
              sequenceOrder: 9,
            ),
            AlarmChallengeConfig(
              id: 0,
              type: ChallengeType.typing,
              sequenceOrder: 20,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      );

      expect(outcome.warnings, isNotEmpty);
      expect(outcome.alarm.label, 'Bangun Pagi');
      expect(outcome.alarm.daysOfWeek, [1, 3, 5]);
      expect(outcome.alarm.soundSource, 'BUNDLED');
      expect(outcome.alarm.soundUri, 'sunrise_chime');

      final loaded = await service.loadAlarm(outcome.alarm.id);
      expect(loaded, isNotNull);
      expect(loaded!.challenges[0].sequenceOrder, 1);
      expect(loaded.challenges[1].sequenceOrder, 2);
    });

    test('warns about nearby active alarms on save', () async {
      final now = DateTime.now();
      await service.saveAlarm(
        Alarm(
          id: 0,
          label: 'Alarm 1',
          hour: 6,
          minute: 0,
          enabled: true,
          createdAt: now,
          updatedAt: now,
        ),
      );

      final second = await service.saveAlarm(
        Alarm(
          id: 0,
          label: 'Alarm 2',
          hour: 6,
          minute: 5,
          enabled: true,
          createdAt: now,
          updatedAt: now,
        ),
      );

      expect(
        second.warnings.any((w) => w.contains('Berdekatan dengan alarm')),
        isTrue,
      );
    });

    test('toggles, duplicates, deletes with snapshot, and restores alarm via service',
        () async {
      final now = DateTime(2026, 11, 26, 5, 0);
      final saved = await service.saveAlarm(
        Alarm(
          id: 0,
          label: 'Alarm Kerja',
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

      // Toggle off & back on
      final off = await service.toggleAlarmWithOutcome(
        saved.alarm.id,
        false,
        reference: now,
      );
      expect(off!.alarm.enabled, isFalse);
      expect(off.statusMessage, contains('dinonaktifkan'));

      final on = await service.toggleAlarmWithOutcome(
        saved.alarm.id,
        true,
        reference: now,
      );
      expect(on!.alarm.enabled, isTrue);
      expect(on.scheduleResult.scheduled, isTrue);

      // Duplicate alarm
      final duplicated = await service.duplicateAlarm(saved.alarm.id);
      expect(duplicated, isNotNull);
      expect(duplicated!.alarm.label, 'Alarm Kerja (Salinan)');
      expect(duplicated.alarm.challenges.single.type, ChallengeType.math);

      // Delete original -> returns snapshot + nextActiveAlarm (the duplicate)
      final deleted = await service.deleteAlarmWithOutcome(
        saved.alarm.id,
        reference: now,
      );
      expect(deleted.deleted, isTrue);
      expect(deleted.deletedAlarm?.id, saved.alarm.id);
      expect(deleted.nextActiveAlarm?.id, duplicated.alarm.id);

      // Restore deleted snapshot
      await service.restoreAlarm(deleted.deletedAlarm!);
      final restored = await service.loadAlarm(saved.alarm.id);
      expect(restored?.label, 'Alarm Kerja');
    });
  });
}
