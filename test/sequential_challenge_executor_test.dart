import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/models/alarm_log.dart';
import 'package:wakequest/core/repositories/alarm_challenge_repository.dart';
import 'package:wakequest/core/repositories/alarm_log_repository.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/challenges/sequential_challenge_executor.dart';

void main() {
  sqfliteFfiInit();

  late WakeQuestDatabase database;
  late SqliteAlarmRepository alarmRepo;
  late SqliteAlarmChallengeRepository challengeRepo;
  late SqliteAlarmLogRepository logRepo;

  setUp(() async {
    database = WakeQuestDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    alarmRepo = SqliteAlarmRepository(database: database);
    await alarmRepo.initialize();
    challengeRepo = SqliteAlarmChallengeRepository(database: database);
    logRepo = SqliteAlarmLogRepository(database: database);
  });

  tearDown(() async {
    await database.close();
  });

  test('executes chained challenges in strict order, persists resume state, enforces required vs optional skip',
      () async {
    var clock = DateTime(2026, 11, 26, 6, 0, 0);
    final alarm = await alarmRepo.createAlarmAsync(
      Alarm(
        id: 0,
        label: 'Kombinasi 3 Langkah',
        hour: 6,
        minute: 0,
        challenges: const [
          AlarmChallengeConfig(
            id: 1,
            type: ChallengeType.math,
            difficulty: ChallengeDifficulty.medium,
            sequenceOrder: 1,
            isRequired: true,
          ),
          AlarmChallengeConfig(
            id: 2,
            type: ChallengeType.memory,
            difficulty: ChallengeDifficulty.easy,
            sequenceOrder: 2,
            isRequired: false,
          ),
          AlarmChallengeConfig(
            id: 3,
            type: ChallengeType.typing,
            difficulty: ChallengeDifficulty.easy,
            sequenceOrder: 3,
            isRequired: true,
          ),
        ],
        createdAt: clock,
        updatedAt: clock,
      ),
    );
    final log = await logRepo.insertLog(
      AlarmLog(
        alarmId: alarm.id,
        alarmLabelSnapshot: alarm.displayLabel,
        scheduledAt: clock,
        firedAt: clock,
        finalStatus: AlarmLogStatus.ringing,
        createdAt: clock,
      ),
    );

    final executor = SequentialChallengeExecutor(
      database: database,
      challengeRepository: challengeRepo,
      nowProvider: () => clock,
    );

    var state = await executor.startRun(alarm: alarm, alarmLogId: log.id);
    expect(state.session.currentIndex, 0);
    expect(state.status, CombinationRunStatus.inProgress);

    // Trying to skip required step 0 must be rejected
    final rejectedSkip = await executor.skipCurrentOptionalStep(state);
    expect(rejectedSkip.lastActionRejectedReason, 'REQUIRED_STEP_CANNOT_SKIP');
    expect(rejectedSkip.session.currentIndex, 0);

    // Wrong attempt + pass step 0 (Math)
    clock = clock.add(const Duration(seconds: 5));
    state = await executor.recordWrongAttempt(state, errorType: 'WRONG_ANSWER');
    clock = clock.add(const Duration(seconds: 4));
    state = await executor.completeCurrentStep(state);
    expect(state.session.currentIndex, 1);
    expect(state.session.completedCount, 1);

    // Simulate process restart: resume from SQLite
    final resumed = await executor.resumeRun(alarm: alarm, alarmLogId: log.id);
    expect(resumed, isNotNull);
    expect(resumed!.session.currentIndex, 1);
    expect(resumed.session.completedSteps, {0});
    expect(resumed.session.attemptsForStep(0), 2);

    // Skip optional step 1 (Memory)
    clock = clock.add(const Duration(seconds: 2));
    state = await executor.skipCurrentOptionalStep(resumed);
    expect(state.session.currentIndex, 2);
    expect(state.session.skippedCount, 1);

    // Complete final required step 2 (Typing)
    clock = clock.add(const Duration(seconds: 8));
    state = await executor.completeCurrentStep(state);
    expect(state.isFinished, isTrue);
    expect(state.status, CombinationRunStatus.completed);

    final result = state.buildResult(clock);
    expect(result.allCompleted, isTrue);
    expect(result.completedCount, 2);
    expect(result.skippedCount, 1);
    expect(result.totalAttempts, 3);

    final loggedAttempts = await challengeRepo.fetchAttemptsByLogId(log.id);
    expect(loggedAttempts.length, 3);
  });
}
