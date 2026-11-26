import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/repositories/challenge_combination_repository.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';

void main() {
  sqfliteFfiInit();

  late WakeQuestDatabase database;
  late SqliteAlarmRepository alarmRepo;
  late SqliteChallengeCombinationRepository comboRepo;

  setUp(() async {
    database = WakeQuestDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    alarmRepo = SqliteAlarmRepository(database: database);
    await alarmRepo.initialize();
    comboRepo = SqliteChallengeCombinationRepository(database: database);
  });

  tearDown(() async {
    await database.close();
  });

  test('saves ordered combination for alarm, lists built-in presets, and applies custom preset',
      () async {
    final now = DateTime(2026, 11, 26, 5, 30);
    final alarm = await alarmRepo.createAlarmAsync(
      Alarm(
        id: 0,
        label: 'Alarm Gabungan',
        hour: 5,
        minute: 30,
        createdAt: now,
        updatedAt: now,
      ),
    );

    final presets = await comboRepo.fetchPresets();
    expect(presets.length, 3);
    expect(presets.every((p) => p.isBuiltin), isTrue);

    // Save custom preset
    final custom = await comboRepo.saveCustomPreset(
      name: 'Rutinitas Ujian',
      description: 'Math + Typing + Puzzle opsional',
      items: const [
        AlarmChallengeConfig(
          id: 0,
          type: ChallengeType.math,
          difficulty: ChallengeDifficulty.hard,
          sequenceOrder: 1,
          isRequired: true,
        ),
        AlarmChallengeConfig(
          id: 0,
          type: ChallengeType.typing,
          difficulty: ChallengeDifficulty.medium,
          sequenceOrder: 2,
          isRequired: true,
        ),
        AlarmChallengeConfig(
          id: 0,
          type: ChallengeType.puzzle,
          difficulty: ChallengeDifficulty.easy,
          sequenceOrder: 3,
          isRequired: false,
        ),
      ],
    );
    expect(custom.isBuiltin, isFalse);
    expect(custom.items, hasLength(3));

    // Apply custom preset to alarm
    final applied = await comboRepo.applyPresetToAlarm(
      alarmId: alarm.id,
      presetId: custom.id,
    );
    expect(applied, isNotNull);
    expect(applied!.totalCount, 3);
    expect(applied.requiredCount, 2);
    expect(applied.optionalCount, 1);
    expect(applied.estimatedSeconds, greaterThan(60));
    expect(applied.items.map((c) => c.sequenceOrder).toList(), [1, 2, 3]);

    // Protecting builtin preset deletion vs allowing custom deletion
    expect(await comboRepo.deleteCustomPreset(presets.first.id), isFalse);
    expect(await comboRepo.deleteCustomPreset(custom.id), isTrue);
  });
}
