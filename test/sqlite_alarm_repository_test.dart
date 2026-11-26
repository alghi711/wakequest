import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';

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
  });
}
