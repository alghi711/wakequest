import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/models/alarm_log.dart';
import 'package:wakequest/core/repositories/alarm_challenge_repository.dart';
import 'package:wakequest/core/repositories/alarm_log_repository.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/alarm_runtime_emergency_controller.dart';
import 'package:wakequest/core/services/alarm_scheduler_port.dart';
import 'package:wakequest/core/services/challenges/alarm_dismissal_coordinator.dart';
import 'package:wakequest/core/services/challenges/combination_alarm_stop_service.dart';
import 'package:wakequest/core/services/challenges/sequential_challenge_executor.dart';
import 'package:wakequest/core/services/emergency_stop_service.dart';
import 'package:wakequest/core/services/native_alarm_scheduler.dart';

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

  const channel = NativeAlarmScheduler.defaultChannel;
  late WakeQuestDatabase database;
  late SqliteAlarmRepository alarmRepo;
  late SqliteAlarmChallengeRepository challengeRepo;
  late SqliteAlarmLogRepository logRepo;
  late _SpyScheduler scheduler;
  late int windowFlagsReleaseCount;

  setUp(() async {
    windowFlagsReleaseCount = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'releaseAlarmWindowFlags') {
        windowFlagsReleaseCount++;
        return true;
      }
      if (call.method == 'stopAlarmVibration') {
        return true;
      }
      return null;
    });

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
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await database.close();
  });

  test('runtime Emergency Stop aborts active challenge chain, releases window flags, and is idempotent',
      () async {
    final now = DateTime(2026, 11, 26, 6, 0);
    final alarm = await alarmRepo.createAlarmAsync(
      Alarm(
        id: 0,
        label: 'Alarm Multi Tantangan',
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
    final emergencyService = EmergencyStopService(
      scheduler: scheduler,
      logRepository: logRepo,
      nowProvider: () => now,
    );
    final comboStop = CombinationAlarmStopService(
      executor: executor,
      dismissalCoordinator: coordinator,
      nowProvider: () => now,
    );

    final controller = AlarmRuntimeEmergencyController(
      emergencyStopService: emergencyService,
      combinationStopService: comboStop,
      nowProvider: () => now,
    );

    final log = await coordinator.beginRingingSession(alarm);
    final execState = await executor.startRun(alarm: alarm, alarmLogId: log.id);

    controller.attachSession(alarm: alarm, executionState: execState);
    expect(controller.isEmergencyStopAvailable, isTrue);

    final first = await controller.invokeEmergencyStop(finalVolumePercent: 55);
    expect(first.stopped, isTrue);
    expect(first.abortedChallengeChain, isTrue);
    expect(first.windowFlagsReleased, isTrue);
    expect(first.log?.finalStatus, AlarmLogStatus.emergencyStopped);
    expect(scheduler.stopped, [(alarm.id, true)]);
    expect(windowFlagsReleaseCount, greaterThanOrEqualTo(1));

    // Rapid second tap must be idempotent (no duplicate stop/log writes)
    final second = await controller.invokeEmergencyStop(finalVolumePercent: 55);
    expect(second.log?.id, first.log?.id);
    expect(scheduler.stopped, hasLength(1));

    final resumed = await executor.resumeRun(alarm: alarm, alarmLogId: log.id);
    expect(resumed?.status, CombinationRunStatus.emergencyStopped);
  });
}
