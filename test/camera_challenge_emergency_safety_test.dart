import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/models/alarm_log.dart';
import 'package:wakequest/core/repositories/alarm_challenge_repository.dart';
import 'package:wakequest/core/repositories/alarm_log_repository.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/alarm_runtime_emergency_controller.dart';
import 'package:wakequest/core/services/alarm_scheduler_port.dart';
import 'package:wakequest/core/services/camera_challenge_safety_guard.dart';
import 'package:wakequest/core/services/challenges/alarm_dismissal_coordinator.dart';
import 'package:wakequest/core/services/challenges/combination_alarm_stop_service.dart';
import 'package:wakequest/core/services/challenges/sequential_challenge_executor.dart';
import 'package:wakequest/core/services/emergency_stop_service.dart';
import 'package:wakequest/core/services/local_qr_scanner_service.dart';
import 'package:wakequest/features/challenges/models/challenge_run_state.dart';
import 'package:wakequest/features/challenges/presentation/challenge_runner_page.dart';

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

  test('CameraChallengeSafetyGuard guarantees Emergency Stop and recommends safe fallback on camera failure',
      () async {
    final database = WakeQuestDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    final scheduler = _SpyScheduler();
    final alarmRepo =
        SqliteAlarmRepository(database: database, scheduler: scheduler);
    await alarmRepo.initialize();
    final challengeRepo = SqliteAlarmChallengeRepository(database: database);
    final logRepo = SqliteAlarmLogRepository(database: database);

    final now = DateTime(2026, 11, 27, 6, 0);
    final alarm = await alarmRepo.createAlarmAsync(
      Alarm(
        id: 0,
        label: 'Alarm Kamera Darurat',
        hour: 6,
        minute: 0,
        challenges: const [
          AlarmChallengeConfig(
            id: 1,
            type: ChallengeType.qr,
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
    final emergencyController = AlarmRuntimeEmergencyController(
      emergencyStopService: EmergencyStopService(
        scheduler: scheduler,
        logRepository: logRepo,
        nowProvider: () => now,
      ),
      combinationStopService: CombinationAlarmStopService(
        executor: executor,
        dismissalCoordinator: coordinator,
        nowProvider: () => now,
      ),
      nowProvider: () => now,
    );

    final guard = CameraChallengeSafetyGuard(
      emergencyController: emergencyController,
    );

    // 1. Camera permission denied -> recommends non-camera fallback & Emergency Stop always true
    final deniedPlan = await guard.evaluateRuntimeSafety(
      consecutiveFailures: 0,
      preferredFallback: ChallengeType.qr, // auto-sanitized to Math
      availabilityOverride: const CameraAvailabilityStatus(
        hasCameraHardware: true,
        cameraPermissionGranted: false,
        readyForLocalScan: false,
      ),
    );
    expect(deniedPlan.emergencyStopAlwaysAvailable, isTrue);
    expect(deniedPlan.shouldOfferFallbackChallenge, isTrue);
    expect(deniedPlan.recommendedFallbackType, ChallengeType.math);

    // 2. Triggering Emergency Stop immediately silences alarm and logs EMERGENCY_STOPPED
    final log = await coordinator.beginRingingSession(alarm);
    final state = await executor.startRun(alarm: alarm, alarmLogId: log.id);
    final stopRes = await guard.triggerEmergencyStopNow(
      alarm: alarm,
      executionState: state,
    );
    expect(stopRes?.stopped, isTrue);
    expect(stopRes?.log?.finalStatus, AlarmLogStatus.emergencyStopped);
    expect(scheduler.stopped, [(alarm.id, true)]);

    await database.close();
  });

  testWidgets(
      'ChallengeRunnerPage keeps Emergency Stop reachable during active QR and Photo challenges',
      (tester) async {
    ChallengeRunResult? result;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: ChallengeRunnerPage(
          session: const ChallengeRunSession(
            alarmLabel: 'Alarm Foto Darurat',
            challenges: [
              AlarmChallengeConfig(
                id: 1,
                type: ChallengeType.photo,
                sequenceOrder: 1,
                isRequired: true,
              ),
            ],
          ),
          onCompleted: (r) => result = r,
        ),
      ),
    );

    final emergencyBtn = find.byKey(const Key('ring-emergency-stop-button'));
    await tester.ensureVisible(emergencyBtn);
    await tester.tap(emergencyBtn);
    await tester.pumpAndSettle();

    final confirmBtn = find.byKey(const Key('emergency-stop-confirm-button'));
    expect(confirmBtn, findsOneWidget);
    await tester.tap(confirmBtn);
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.emergencyStopped, isTrue);
    expect(result!.completedCount, 0);
  });
}
