import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_log.dart';
import 'package:wakequest/core/repositories/alarm_challenge_repository.dart';
import 'package:wakequest/core/repositories/alarm_log_repository.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/local_qr_scanner_service.dart';
import 'package:wakequest/core/services/qr_target_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  const channel = LocalQrScannerService.defaultChannel;
  late WakeQuestDatabase database;
  late SqliteAlarmRepository alarmRepo;
  late SqliteAlarmChallengeRepository challengeRepo;
  late SqliteAlarmLogRepository logRepo;
  late QrTargetService qrTargetService;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'checkCameraAvailability':
          return <String, Object?>{
            'hasCameraHardware': true,
            'cameraPermissionGranted': true,
            'readyForLocalScan': true,
          };
        case 'requestCameraPermission':
          return true;
        case 'scanQrOnce':
          return <String, Object?>{
            'scanned': true,
            'payload': 'WAKEQUEST-BATHROOM-01',
          };
      }
      return null;
    });

    database = WakeQuestDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    alarmRepo = SqliteAlarmRepository(database: database);
    await alarmRepo.initialize();
    challengeRepo = SqliteAlarmChallengeRepository(database: database);
    logRepo = SqliteAlarmLogRepository(database: database);
    qrTargetService = QrTargetService(database: database);
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await database.close();
  });

  test('checks local camera readiness, scans QR payload, verifies against SQLite target, and logs attempts',
      () async {
    final now = DateTime(2026, 11, 27, 6, 0);
    final alarm = await alarmRepo.createAlarmAsync(
      Alarm(
        id: 0,
        label: 'Bangun Mandi',
        hour: 6,
        minute: 0,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await qrTargetService.assignQrToAlarm(
      alarmId: alarm.id,
      label: 'QR Kamar Mandi',
      qrValue: 'WAKEQUEST-BATHROOM-01',
    );
    final log = await logRepo.insertLog(
      AlarmLog(
        alarmId: alarm.id,
        alarmLabelSnapshot: alarm.displayLabel,
        scheduledAt: now,
        firedAt: now,
        finalStatus: AlarmLogStatus.ringing,
        createdAt: now,
      ),
    );

    final scanner = LocalQrScannerService(
      qrTargetService: qrTargetService,
      challengeRepository: challengeRepo,
      nowProvider: () => now.add(const Duration(seconds: 6)),
    );

    final availability = await scanner.checkCameraAvailability();
    expect(availability.readyForLocalScan, isTrue);

    final scanned = await scanner.scanQrOnce();
    expect(scanned, 'WAKEQUEST-BATHROOM-01');

    // Wrong QR logged as failure
    final wrong = await scanner.verifyForAlarm(
      alarmId: alarm.id,
      scannedValue: 'RANDOM-QR-999',
      alarmLogId: log.id,
      startedAt: now,
      attemptNo: 1,
    );
    expect(wrong.matched, isFalse);
    expect(wrong.errorType, 'QR_MISMATCH');

    // Matching QR logged as success
    final right = await scanner.verifyForAlarm(
      alarmId: alarm.id,
      scannedValue: '  $scanned  ',
      alarmLogId: log.id,
      startedAt: now,
      attemptNo: 2,
    );
    expect(right.matched, isTrue);
    expect(right.errorType, isNull);

    final attempts = await challengeRepo.fetchAttemptsByLogId(log.id);
    expect(attempts, hasLength(2));
    expect(attempts[0].success, isFalse);
    expect(attempts[1].success, isTrue);
  });

  test('returns NO_TARGET_REGISTERED when alarm has no QR target in SQLite',
      () async {
    final scanner = LocalQrScannerService(qrTargetService: qrTargetService);
    final res = await scanner.verifyForAlarm(
      alarmId: 999,
      scannedValue: 'ANY-QR',
    );
    expect(res.matched, isFalse);
    expect(res.errorType, 'NO_TARGET_REGISTERED');
  });
}
