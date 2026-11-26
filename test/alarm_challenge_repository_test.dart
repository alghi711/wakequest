import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/repositories/alarm_challenge_repository.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';

void main() {
  sqfliteFfiInit();

  late WakeQuestDatabase database;
  late SqliteAlarmRepository alarmRepo;
  late SqliteAlarmChallengeRepository repo;

  setUp(() async {
    database = WakeQuestDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    alarmRepo = SqliteAlarmRepository(database: database);
    await alarmRepo.initialize();
    repo = SqliteAlarmChallengeRepository(database: database);
  });

  tearDown(() async {
    await database.close();
  });

  test('supports add, update, reorder, remove, and delete per alarm cleanly',
      () async {
    final now = DateTime(2026, 11, 26, 6, 30);
    final alarm = await alarmRepo.createAlarmAsync(
      Alarm(
        id: 0,
        label: 'Fokus Pagi',
        hour: 6,
        minute: 30,
        createdAt: now,
        updatedAt: now,
      ),
    );

    // Add 3 challenges sequentially
    var list = await repo.addChallengeToAlarm(
      alarm.id,
      const AlarmChallengeConfig(
        id: 0,
        type: ChallengeType.math,
        difficulty: ChallengeDifficulty.easy,
        sequenceOrder: 1,
      ),
    );
    list = await repo.addChallengeToAlarm(
      alarm.id,
      const AlarmChallengeConfig(
        id: 0,
        type: ChallengeType.memory,
        difficulty: ChallengeDifficulty.medium,
        sequenceOrder: 2,
      ),
    );
    list = await repo.addChallengeToAlarm(
      alarm.id,
      const AlarmChallengeConfig(
        id: 0,
        type: ChallengeType.puzzle,
        difficulty: ChallengeDifficulty.hard,
        sequenceOrder: 3,
      ),
    );

    expect(list.map((c) => c.type).toList(), [
      ChallengeType.math,
      ChallengeType.memory,
      ChallengeType.puzzle,
    ]);
    expect(list.map((c) => c.sequenceOrder).toList(), [1, 2, 3]);

    // Update difficulty & config on the second item (memory)
    final updatedMemory = list[1].copyWith(
      difficulty: ChallengeDifficulty.hard,
      isRequired: false,
      config: const {'sequenceLength': 6},
    );
    list = await repo.updateChallengeConfig(alarm.id, updatedMemory);
    expect(list[1].difficulty, ChallengeDifficulty.hard);
    expect(list[1].isRequired, isFalse);
    expect(list[1].config['sequenceLength'], 6);

    // Reorder: puzzle -> math -> memory
    list = await repo.reorderChallengesForAlarm(
      alarm.id,
      [list[2].id, list[0].id, list[1].id],
    );
    expect(list.map((c) => c.type).toList(), [
      ChallengeType.puzzle,
      ChallengeType.math,
      ChallengeType.memory,
    ]);
    expect(list.map((c) => c.sequenceOrder).toList(), [1, 2, 3]);

    // Remove middle challenge (math) and verify sequence re-compacts to [1, 2]
    list = await repo.removeChallengeFromAlarm(alarm.id, list[1].id);
    expect(list.map((c) => c.type).toList(), [
      ChallengeType.puzzle,
      ChallengeType.memory,
    ]);
    expect(list.map((c) => c.sequenceOrder).toList(), [1, 2]);

    // Delete all for alarm
    await repo.deleteForAlarm(alarm.id);
    expect(await repo.fetchForAlarm(alarm.id), isEmpty);
  });
}
