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
import 'package:wakequest/core/services/local_photo_recognition_service.dart';
import 'package:wakequest/core/services/local_qr_scanner_service.dart';
import 'package:wakequest/core/services/photo_target_service.dart';
import 'package:wakequest/core/services/qr_photo_alarm_completion_service.dart';
import 'package:wakequest/core/services/qr_target_service.dart';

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

  test('chains QR -> Photo verification and stops alarm only after both required steps succeed',
      () async {
    final now = DateTime(2026, 11, 27, 6, 0);
    final alarm = await alarmRepo.createAlarmAsync(
      Alarm(
        id: 0,
        label: 'Alarm QR + Foto',
        hour: 6,
        minute: 0,
        challenges: const [
          AlarmChallengeConfig(
            id: 1,
            type: ChallengeType.qr,
            sequenceOrder: 1,
            isRequired: true,
          ),
          AlarmChallengeConfig(
            id: 2,
            type: ChallengeType.photo,
            sequenceOrder: 2,
            isRequired: true,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      ),
    );

    final qrService = QrTargetService(database: database);
    final photoService = PhotoTargetService(database: database);
    await qrService.assignQrToAlarm(
      alarmId: alarm.id,
      label: 'QR Wastafel',
      qrValue: 'WQ-SINK-01',
    );
    await photoService.saveTargetForAlarm(
      alarmId: alarm.id,
      targetLabel: 'toothbrush',
      displayName: 'Sikat Gigi',
      confidenceThreshold: 0.65,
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
    final comboStop = CombinationAlarmStopService(
      executor: executor,
      dismissalCoordinator: coordinator,
      nowProvider: () => now,
    );
    final completionService = QrPhotoAlarmCompletionService(
      qrScannerService: LocalQrScannerService(
        qrTargetService: qrService,
        challengeRepository: challengeRepo,
      ),
      photoRecognitionService: LocalPhotoRecognitionService(
        photoTargetService: photoService,
        challengeRepository: challengeRepo,
      ),
      executor: executor,
      combinationStopService: comboStop,
    );

    final log = await coordinator.beginRingingSession(alarm);
    var state = await executor.startRun(alarm: alarm, alarmLogId: log.id);

    // Wrong QR keeps alarm ringing
    final badQr = await completionService.submitQrScanAndAdvance(
      alarm: alarm,
      executionState: state,
      scannedValue: 'WRONG-QR',
    );
    expect(badQr.stepPassed, isFalse);
    expect(badQr.alarmStopped, isFalse);
    expect(scheduler.stopped, isEmpty);
    state = badQr.executionState;

    // Matching QR passes step 1, still waits for Photo step 2
    final okQr = await completionService.submitQrScanAndAdvance(
      alarm: alarm,
      executionState: state,
      scannedValue: 'WQ-SINK-01',
    );
    expect(okQr.stepPassed, isTrue);
    expect(okQr.alarmStopped, isFalse);
    expect(scheduler.stopped, isEmpty);
    state = okQr.executionState;

    // Matching Photo passes step 2 -> stops alarm and marks SQLite log DISMISSED!
    final okPhoto = await completionService.submitPhotoCaptureAndAdvance(
      alarm: alarm,
      executionState: state,
      candidatesOverride: const [
        DetectedLabelCandidate(label: 'toothbrush', confidence: 0.88),
      ],
      finalVolumePercent: 70,
    );
    expect(okPhoto.stepPassed, isTrue);
    expect(okPhoto.alarmStopped, isTrue);
    expect(scheduler.stopped, [(alarm.id, false)]);

    final finalLog = await logRepo.fetchById(log.id);
    expect(finalLog?.finalStatus, AlarmLogStatus.dismissed);
    expect(finalLog?.challengeCompleted, isTrue);
  });
}
