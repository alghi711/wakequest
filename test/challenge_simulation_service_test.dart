import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/services/challenges/challenge_simulation_service.dart';

void main() {
  sqfliteFfiInit();

  test('executes full multi-challenge simulation in memory with ZERO SQLite persistence side effects',
      () async {
    final database = WakeQuestDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    final db = await database.open();

    var clock = DateTime(2026, 11, 26, 9, 0, 0);
    final service = ChallengeSimulationService(nowProvider: () => clock);

    var state = service.startSimulation(
      alarmLabel: 'Tes Kombinasi Pagi',
      draftChallenges: const [
        AlarmChallengeConfig(
          id: 0,
          type: ChallengeType.math,
          difficulty: ChallengeDifficulty.medium,
          sequenceOrder: 1,
          isRequired: true,
        ),
        AlarmChallengeConfig(
          id: 0,
          type: ChallengeType.memory,
          difficulty: ChallengeDifficulty.easy,
          sequenceOrder: 2,
          isRequired: false,
        ),
        AlarmChallengeConfig(
          id: 0,
          type: ChallengeType.puzzle,
          difficulty: ChallengeDifficulty.easy,
          sequenceOrder: 3,
          isRequired: true,
        ),
      ],
      seed: 42,
    );

    expect(state.persistedToDatabase, isFalse);
    expect(state.payloads, hasLength(3));
    expect(state.payloads[0].mathQuestions, isNotEmpty);
    expect(state.payloads[1].memoryPuzzle?.sequence, isNotEmpty);
    expect(state.payloads[2].puzzleBoard?.board, hasLength(9));

    // Cannot skip required step 0
    final blocked = service.skipCurrentOptionalStep(state);
    expect(blocked.lastSkipRejectedReason, 'REQUIRED_STEP_LOCKED');

    // Wrong attempt + pass step 0 (Math)
    clock = clock.add(const Duration(seconds: 5));
    state = service.recordWrongAttempt(state);
    clock = clock.add(const Duration(seconds: 5));
    state = service.completeCurrentStep(state);

    // Skip optional step 1 (Memory)
    clock = clock.add(const Duration(seconds: 2));
    state = service.skipCurrentOptionalStep(state);

    // Complete step 2 (Puzzle)
    clock = clock.add(const Duration(seconds: 10));
    state = service.completeCurrentStep(state);

    expect(state.isFinished, isTrue);
    final summary = service.buildSummary(state);
    expect(summary.persistedToDatabase, isFalse);
    expect(summary.allCompleted, isTrue);
    expect(summary.completedCount, 2);
    expect(summary.skippedCount, 1);
    expect(summary.totalAttempts, 3);
    expect(summary.elapsed, const Duration(seconds: 22));

    // Verify ZERO rows were written to any runtime/log SQLite table!
    expect((await db.query(DbTables.alarms)), isEmpty);
    expect((await db.query(DbTables.alarmChallenges)), isEmpty);
    expect((await db.query(DbTables.alarmLogs)), isEmpty);
    expect((await db.query(DbTables.challengeAttempts)), isEmpty);
    expect((await db.query(DbTables.challengeCombinationRuns)), isEmpty);

    await database.close();
  });

  test('supports clean cancellation mid-simulation without locking user', () {
    var clock = DateTime(2026, 11, 26, 10, 0, 0);
    final service = ChallengeSimulationService(nowProvider: () => clock);

    var state = service.startSimulation(
      alarmLabel: 'Uji Coba Batal',
      draftChallenges: const [
        AlarmChallengeConfig(
          id: 0,
          type: ChallengeType.typing,
          difficulty: ChallengeDifficulty.hard,
          sequenceOrder: 1,
          isRequired: true,
        ),
      ],
      seed: 9,
    );

    clock = clock.add(const Duration(seconds: 4));
    state = service.cancelSimulation(state);

    final summary = service.buildSummary(state);
    expect(summary.cancelled, isTrue);
    expect(summary.allCompleted, isFalse);
    expect(summary.persistedToDatabase, isFalse);
    expect(summary.elapsed, const Duration(seconds: 4));
  });
}
