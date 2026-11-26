import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/models/alarm_log.dart';
import 'package:wakequest/core/repositories/alarm_challenge_repository.dart';
import 'package:wakequest/core/repositories/alarm_log_repository.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/alarm_scheduler_port.dart';
import 'package:wakequest/core/services/challenges/alarm_dismissal_coordinator.dart';
import 'package:wakequest/core/services/challenges/combination_alarm_stop_service.dart';
import 'package:wakequest/core/services/challenges/sequential_challenge_executor.dart';

class _SpyScheduler implements AlarmSchedulerPort {
  final List<(int id, bool emergency)> stopped = [];

  @override
  Future<void> cancelAlarm(int alarmId) async {}

  @override
  Future<void> rescheduleAll(List<Alarm> alarms) async {}

  @override
  Future<ScheduleResult> scheduleAlarm(Alarm alarm) async =>
      const ScheduleResult(scheduled: true, exact: true);

  @override
  Future<ScheduleResult> scheduleAt(Alarm alarm, DateTime triggerAt) async =>
      ScheduleResult(scheduled: true, exact: true, triggerAt: triggerAt);

  @override
  Future<bool> stopActiveAlarm(int alarmId, {bool emergency = false}) async {
    stopped.add((alarmId, emergency));
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late WakeQuestDatabase database;
  late SqliteAlarmRepository alarmRepo;
  late SqliteAlarmChallengeRepository challengeRepo;
  late SqliteAlarmLogRepository logRepo;
  late _SpyScheduler scheduler;

  setUp(() async {
    database = WakeQuestDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    scheduler = _SpyScheduler();
    alarmRepo = SqliteAlarmRepository(database: database, scheduler: scheduler);
    await alarmRepo.initialize();
    challengeRepo = SqliteAlarmChallengeRepository(database: database);
    logRepo = SqliteAlarmLogRepository(database: database);
  });

  tearDown(() async {
    await database.close();
  });

  test('refuses stopping while required challenges remain, then stops once all required pass (skipping optional)',
      () async {
    final now = DateTime(2026, 11, 26, 6, 0);
    final alarm = await alarmRepo.createAlarmAsync(
      Alarm(
        id: 0,
        label: 'Alarm Wajib + Opsional',
        hour: 6,
        minute: 0,
        challenges: const [
          AlarmChallengeConfig(
            id: 1,
            type: ChallengeType.math,
            sequenceOrder: 1,
            isRequired: true,
          ),
          AlarmChallengeConfig(
            id: 2,
            type: ChallengeType.typing,
            sequenceOrder: 2,
            isRequired: true,
          ),
          AlarmChallengeConfig(
            id: 3,
            type: ChallengeType.puzzle,
            sequenceOrder: 3,
            isRequired: false,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      ),
    );

    final executor = SequentialChallengeExecutor(
      database: database,
      challengeRepository: challengeRepo,
      nowProvider: () => now,
    );
    final coordinator = AlarmDismissalCoordinator(
      scheduler: scheduler,
      logRepository: logRepo,
      challengeRepository: challengeRepo,
      nowProvider: () => now,
    );
    final stopService = CombinationAlarmStopService(
      executor: executor,
      dismissalCoordinator: coordinator,
      nowProvider: () => now,
    );

    final log = await coordinator.beginRingingSession(alarm);
    var state = await executor.startRun(alarm: alarm, alarmLogId: log.id);

    // Complete only 1st required challenge -> still 1 required pending
    state = await executor.completeCurrentStep(state);
    final midCheck = await stopService.tryStopAfterRequiredChallenges(
      alarm: alarm,
      executionState: state,
    );
    expect(midCheck.alarmStopped, isFalse);
    expect(midCheck.reason, 'REQUIRED_CHALLENGES_PENDING');
    expect(midCheck.completedRequiredCount, 1);
    expect(midCheck.totalRequiredCount, 2);
    expect(scheduler.stopped, isEmpty);

    // Complete 2nd required challenge -> trailing optional challenge auto-resolves & alarm stops!
    state = await executor.completeCurrentStep(state);
    final finalCheck = await stopService.tryStopAfterRequiredChallenges(
      alarm: alarm,
      executionState: state,
      finalVolumePercent: 60,
    );
    expect(finalCheck.alarmStopped, isTrue);
    expect(finalCheck.emergencyStopped, isFalse);
    expect(finalCheck.completedRequiredCount, 2);
    expect(finalCheck.skippedOptionalCount, 1);
    expect(finalCheck.dismissalResult?.log?.finalStatus, AlarmLogStatus.dismissed);
    expect(scheduler.stopped, [(alarm.id, false)]);
  });

  test('stopWithEmergency aborts chain and silences alarm immediately', () async {
    final now = DateTime(2026, 11, 26, 6, 30);
    final alarm = await alarmRepo.createAlarmAsync(
      Alarm(
        id: 0,
        label: 'Darurat Kombinasi',
        hour: 6,
        minute: 30,
        challenges: const [
          AlarmChallengeConfig(
            id: 1,
            type: ChallengeType.math,
            sequenceOrder: 1,
            isRequired: true,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      ),
    );

    final executor = SequentialChallengeExecutor(
      database: database,
      challengeRepository: challengeRepo,
      nowProvider: () => now,
    );
    final coordinator = AlarmDismissalCoordinator(
      scheduler: scheduler,
      logRepository: logRepo,
      challengeRepository: challengeRepo,
      nowProvider: () => now,
    );
    final stopService = CombinationAlarmStopService(
      executor: executor,
      dismissalCoordinator: coordinator,
      nowProvider: () => now,
    );

    final log = await coordinator.beginRingingSession(alarm);
    final state = await executor.startRun(alarm: alarm, alarmLogId: log.id);

    final outcome = await stopService.stopWithEmergency(
      alarm: alarm,
      executionState: state,
    );
    expect(outcome.alarmStopped, isTrue);
    expect(outcome.emergencyStopped, isTrue);
    expect(
      outcome.dismissalResult?.log?.finalStatus,
      AlarmLogStatus.emergencyStopped,
    );
    expect(scheduler.stopped, [(alarm.id, true)]);
  });
}
