import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_log.dart';
import 'package:wakequest/core/repositories/alarm_challenge_repository.dart';
import 'package:wakequest/core/repositories/alarm_log_repository.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/local_photo_recognition_service.dart';
import 'package:wakequest/core/services/local_qr_scanner_service.dart';
import 'package:wakequest/core/services/photo_target_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  const channel = LocalQrScannerService.defaultChannel;
  late WakeQuestDatabase database;
  late SqliteAlarmRepository alarmRepo;
  late SqliteAlarmChallengeRepository challengeRepo;
  late SqliteAlarmLogRepository logRepo;
  late PhotoTargetService photoTargetService;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'classifyLocalImage') {
        return <String, Object?>{
          'processedLocally': true,
          'offlineOnly': true,
          'candidates': [
            {'label': 'coffee cup', 'confidence': 0.87},
            {'label': 'table', 'confidence': 0.54},
          ],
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
    photoTargetService = PhotoTargetService(database: database);
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await database.close();
  });

  test('validates offline synonym match via native classifier, rejects low confidence/mismatch, and logs attempts',
      () async {
    final now = DateTime(2026, 11, 27, 6, 15);
    final alarm = await alarmRepo.createAlarmAsync(
      Alarm(
        id: 0,
        label: 'Ngopi Pagi',
        hour: 6,
        minute: 15,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await photoTargetService.saveTargetForAlarm(
      alarmId: alarm.id,
      targetLabel: 'cup',
      displayName: 'Cangkir / Gelas',
      confidenceThreshold: 0.70,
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

    final service = LocalPhotoRecognitionService(
      photoTargetService: photoTargetService,
      challengeRepository: challengeRepo,
      nowProvider: () => now.add(const Duration(seconds: 5)),
    );

    // 1. Low confidence on matching label
    final low = await service.verifyPhotoForAlarm(
      alarmId: alarm.id,
      candidatesOverride: const [
        DetectedLabelCandidate(label: 'mug', confidence: 0.52),
      ],
      alarmLogId: log.id,
      startedAt: now,
      attemptNo: 1,
    );
    expect(low.matched, isFalse);
    expect(low.errorType, 'LOW_CONFIDENCE');

    // 2. Wrong object
    final wrong = await service.verifyPhotoForAlarm(
      alarmId: alarm.id,
      candidatesOverride: const [
        DetectedLabelCandidate(label: 'pillow', confidence: 0.91),
      ],
      alarmLogId: log.id,
      startedAt: now,
      attemptNo: 2,
    );
    expect(wrong.matched, isFalse);
    expect(wrong.errorType, 'OBJECT_MISMATCH');

    // 3. Native local classifier returns synonym "coffee cup" at 0.87 >= 0.70 -> PASS!
    final pass = await service.verifyPhotoForAlarm(
      alarmId: alarm.id,
      localImagePath: '/cache/morning_frame.jpg',
      alarmLogId: log.id,
      startedAt: now,
      attemptNo: 3,
    );
    expect(pass.matched, isTrue);
    expect(pass.processedOfflineOnly, isTrue);
    expect(pass.bestCandidate?.label, 'coffee cup');

    final attempts = await challengeRepo.fetchAttemptsByLogId(log.id);
    expect(attempts, hasLength(3));
    expect(attempts.last.success, isTrue);
  });
}
