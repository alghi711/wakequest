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
  Future<void> cancelAlarm(int alarmId) async {}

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
  });
}
