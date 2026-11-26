import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/next_alarm_calculator.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  group('NextAlarmCalculator edge cases', () {
    test('rolls single-day repeating alarm forward 7 days when current slot passed',
        () {
      final fridayAfter = DateTime(2026, 11, 27, 9, 0, 1); // Friday 09:00:01
      final fridayAlarm = Alarm(
        id: 1,
        label: 'Jumat Pagi',
        hour: 9,
        minute: 0,
        daysOfWeek: const [5],
        repeatEnabled: true,
        enabled: true,
        createdAt: fridayAfter,
        updatedAt: fridayAfter,
      );

      final next = NextAlarmCalculator.computeNextTrigger(
        fridayAlarm,
        fridayAfter,
      );
      expect(next, DateTime(2026, 12, 4, 9, 0));
    });

    test('detects simultaneous active alarms and breaks ties by lowest id', () {
      final ref = DateTime(2026, 11, 26, 5, 0);
      final alarms = [
        Alarm(
          id: 5,
          label: 'Alarm B',
          hour: 6,
          minute: 0,
          enabled: true,
          createdAt: ref,
          updatedAt: ref,
        ),
        Alarm(
          id: 2,
          label: 'Alarm A',
          hour: 6,
          minute: 0,
          enabled: true,
          createdAt: ref,
          updatedAt: ref,
        ),
      ];

      final next = NextAlarmCalculator.findNextActive(alarms, ref)!;
      expect(next.alarm.id, 2);
      expect(next.remaining, const Duration(hours: 1));

      final simultaneous =
          NextAlarmCalculator.findSimultaneousNext(alarms, ref);
      expect(simultaneous.map((r) => r.alarm.id).toList(), [2, 5]);
    });
  });

  group('SqliteAlarmRepository.queryNextActiveAlarm', () {
    late WakeQuestDatabase wakeDb;
    late SqliteAlarmRepository repo;

    setUp(() async {
      wakeDb = WakeQuestDatabase(
        factory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      repo = SqliteAlarmRepository(database: wakeDb);
      await repo.initialize();
    });

    tearDown(() async {
      await wakeDb.close();
    });

    test('queries only enabled alarms with challenges and returns null when none active',
        () async {
      final ref = DateTime(2026, 11, 26, 7, 0);

      expect(await repo.queryNextActiveAlarm(ref), isNull);

      await repo.createAlarmAsync(
        Alarm(
          id: 0,
          label: 'Nonaktif Lebih Awal',
          hour: 7,
          minute: 15,
          enabled: false,
          createdAt: ref,
          updatedAt: ref,
        ),
      );

      await repo.createAlarmAsync(
        Alarm(
          id: 0,
          label: 'Aktif Berikutnya',
          hour: 8,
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
          createdAt: ref,
          updatedAt: ref,
        ),
      );

      final result = await repo.queryNextActiveAlarm(ref);
      expect(result, isNotNull);
      expect(result!.alarm.label, 'Aktif Berikutnya');
      expect(result.triggerAt, DateTime(2026, 11, 26, 8, 30));
      expect(result.remaining, const Duration(hours: 1, minutes: 30));
      expect(result.alarm.challenges.single.type, ChallengeType.math);
    });
  });
}
