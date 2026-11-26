import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/models/alarm_log.dart';
import 'package:wakequest/core/repositories/alarm_challenge_repository.dart';
import 'package:wakequest/core/repositories/alarm_log_repository.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/challenges/challenge_validation_service.dart';
import 'package:wakequest/core/services/challenges/math_challenge_engine.dart';
import 'package:wakequest/core/services/challenges/puzzle_challenge_engine.dart';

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

  test('validates Math, Memory, Typing, Puzzle attempts and marks alarm log dismissed',
      () async {
    var clock = DateTime(2026, 11, 26, 6, 0, 0);
    final alarm = await alarmRepo.createAlarmAsync(
      Alarm(
        id: 0,
        label: 'Ujian Pagi',
        hour: 6,
        minute: 0,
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

    final service = ChallengeValidationService(
      challengeRepository: challengeRepo,
      logRepository: logRepo,
      nowProvider: () => clock,
    );

    // 1. Math wrong then right
    const question = MathQuestion(
      expression: '8 + 7',
      answer: 15,
      difficulty: ChallengeDifficulty.easy,
    );
    final mathStart = clock;
    clock = clock.add(const Duration(seconds: 4));
    final mathFail = await service.validateAndRecordMath(
      alarmLogId: log.id,
      question: question,
      userInput: '14',
      startedAt: mathStart,
      attemptNo: 1,
    );
    expect(mathFail.passed, isFalse);
    expect(mathFail.errorType, 'WRONG_ANSWER');

    clock = clock.add(const Duration(seconds: 3));
    final mathPass = await service.validateAndRecordMath(
      alarmLogId: log.id,
      question: question,
      userInput: '15',
      startedAt: mathStart,
      attemptNo: 2,
    );
    expect(mathPass.passed, isTrue);

    // 2. Memory success
    final memStart = clock;
    clock = clock.add(const Duration(seconds: 5));
    final memPass = await service.validateAndRecordMemory(
      alarmLogId: log.id,
      expectedSequence: const [1, 3, 2],
      enteredSequence: const [1, 3, 2],
      difficulty: ChallengeDifficulty.easy,
      startedAt: memStart,
      attemptNo: 1,
    );
    expect(memPass.passed, isTrue);

    // 3. Typing case mismatch on hard then pass
    final typeStart = clock;
    clock = clock.add(const Duration(seconds: 6));
    final typeFail = await service.validateAndRecordTyping(
      alarmLogId: log.id,
      targetSentence: 'Bangun Pagi!',
      typedText: 'bangun pagi!',
      difficulty: ChallengeDifficulty.hard,
      startedAt: typeStart,
      attemptNo: 1,
    );
    expect(typeFail.passed, isFalse);
    expect(typeFail.errorType, 'CASE_MISMATCH');

    // 4. Puzzle solved
    final puzzleStart = clock;
    clock = clock.add(const Duration(seconds: 8));
    final puzzlePass = await service.validateAndRecordPuzzle(
      alarmLogId: log.id,
      currentBoard: PuzzleChallengeEngine.solvedBoard,
      difficulty: ChallengeDifficulty.medium,
      startedAt: puzzleStart,
      attemptNo: 1,
    );
    expect(puzzlePass.passed, isTrue);

    final completedLog = await service.markAllChallengesCompleted(
      alarmLogId: log.id,
      finalVolumePercent: 70,
    );
    expect(completedLog, isNotNull);
    expect(completedLog!.challengeCompleted, isTrue);
    expect(completedLog.finalStatus, AlarmLogStatus.dismissed);
    expect(completedLog.challengeAttempts, 5);
    expect(completedLog.finalVolumePercent, 70);

    final summary = await service.summarizeAttempts(log.id);
    expect(summary.totalAttempts, 5);
    expect(summary.successfulAttempts, 3);
    expect(summary.failedAttempts, 2);
    expect(summary.totalDurationMs, greaterThan(0));
  });
}
