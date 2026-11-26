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
import 'package:wakequest/features/challenges/models/challenge_run_state.dart';

class _SpyScheduler implements AlarmSchedulerPort {
  final List<(int id, bool emergency)> stopped = [];
  final List<int> rescheduledIds = [];
  final List<(int id, DateTime at)> scheduledAt = [];
  final List<int> cancelled = [];

  @override
  Future<void> cancelAlarm(int alarmId) async {
    cancelled.add(alarmId);
  }

  @override
  Future<void> rescheduleAll(List<Alarm> alarms) async {}

  @override
  Future<ScheduleResult> scheduleAlarm(Alarm alarm) async {
    rescheduledIds.add(alarm.id);
    return const ScheduleResult(scheduled: true, exact: true);
  }

  @override
  Future<ScheduleResult> scheduleAt(Alarm alarm, DateTime triggerAt) async {
    scheduledAt.add((alarm.id, triggerAt));
    return ScheduleResult(scheduled: true, exact: true, triggerAt: triggerAt);
  }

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

  test('blocks dismissal if required challenges incomplete, dismisses & schedules Wake-up Check once completed',
      () async {
    final now = DateTime(2026, 11, 26, 6, 0);
    final alarm = await alarmRepo.createAlarmAsync(
      Alarm(
        id: 0,
        label: 'Kerja Pagi',
        hour: 6,
        minute: 0,
        repeatEnabled: true,
        daysOfWeek: const [1, 2, 3, 4, 5],
        wakeupCheckDelayMin: 5,
        challenges: const [
          AlarmChallengeConfig(
            id: 1,
            type: ChallengeType.math,
            difficulty: ChallengeDifficulty.medium,
            sequenceOrder: 1,
            isRequired: true,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      ),
    );

    final coordinator = AlarmDismissalCoordinator(
      scheduler: scheduler,
      logRepository: logRepo,
      challengeRepository: challengeRepo,
      nowProvider: () => now,
    );

    final ringingLog = await coordinator.beginRingingSession(alarm);
    expect(ringingLog.finalStatus, AlarmLogStatus.ringing);

    // Incomplete challenges must NOT stop the alarm
    final blocked = await coordinator.dismissAlarm(
      alarm: alarm,
      alarmLogId: ringingLog.id,
      challengeResult: ChallengeRunResult(
        allCompleted: false,
        emergencyStopped: false,
        totalAttempts: 1,
        completedCount: 0,
        totalCount: 1,
        steps: const <ChallengeStepResult>[],
        completedAt: now,
      ),
    );
    expect(blocked.dismissed, isFalse);
    expect(blocked.reason, 'CHALLENGES_INCOMPLETE');
    expect(scheduler.stopped, isEmpty);

    // Completed challenges silence alarm, reschedule recurring alarm, and schedule Wake-up Check
    final passed = await coordinator.dismissAlarm(
      alarm: alarm,
      alarmLogId: ringingLog.id,
      challengeResult: ChallengeRunResult(
        allCompleted: true,
        emergencyStopped: false,
        totalAttempts: 2,
        completedCount: 1,
        totalCount: 1,
        steps: <ChallengeStepResult>[
          ChallengeStepResult(
            challenge: alarm.challenges.first,
            completed: true,
            attempts: 2,
          ),
        ],
        completedAt: now,
      ),
      finalVolumePercent: 65,
    );
    expect(passed.dismissed, isTrue);
    expect(passed.emergencyStopped, isFalse);
    expect(passed.rescheduledNextOccurrence, isTrue);
    expect(passed.wakeUpCheck?.scheduled, isTrue);
    expect(passed.log?.finalStatus, AlarmLogStatus.dismissed);
    expect(passed.log?.challengeCompleted, isTrue);
    expect(passed.log?.challengeAttempts, 2);
    expect(scheduler.stopped, [(alarm.id, false)]);
    expect(scheduler.rescheduledIds, contains(alarm.id));
  });

  test('Emergency Stop dismisses immediately even when challenges are 0% completed',
      () async {
    final now = DateTime(2026, 11, 26, 6, 15);
    final alarm = await alarmRepo.createAlarmAsync(
      Alarm(
        id: 0,
        label: 'Darurat',
        hour: 6,
        minute: 15,
        challenges: const [
          AlarmChallengeConfig(
            id: 1,
            type: ChallengeType.puzzle,
            difficulty: ChallengeDifficulty.hard,
            sequenceOrder: 1,
            isRequired: true,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      ),
    );

    final coordinator = AlarmDismissalCoordinator(
      scheduler: scheduler,
      logRepository: logRepo,
      challengeRepository: challengeRepo,
      nowProvider: () => now,
    );
    final ringingLog = await coordinator.beginRingingSession(alarm);

    final res = await coordinator.dismissAlarm(
      alarm: alarm,
      alarmLogId: ringingLog.id,
      challengeResult: ChallengeRunResult(
        allCompleted: false,
        emergencyStopped: true,
        totalAttempts: 0,
        completedCount: 0,
        totalCount: 1,
        steps: const <ChallengeStepResult>[],
        completedAt: now,
      ),
    );

    expect(res.dismissed, isTrue);
    expect(res.emergencyStopped, isTrue);
    expect(res.log?.finalStatus, AlarmLogStatus.emergencyStopped);
    expect(res.log?.emergencyStopped, isTrue);
    expect(scheduler.stopped, [(alarm.id, true)]);
  });
}
