import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/alarm_challenge_target_validator.dart';
import 'package:wakequest/core/services/photo_target_service.dart';
import 'package:wakequest/core/services/qr_target_service.dart';

void main() {
  sqfliteFfiInit();

  late WakeQuestDatabase database;
  late SqliteAlarmRepository alarmRepo;
  late QrTargetService qrService;
  late PhotoTargetService photoService;
  late AlarmChallengeTargetValidator validator;

  setUp(() async {
    database = WakeQuestDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    alarmRepo = SqliteAlarmRepository(database: database);
    await alarmRepo.initialize();
    qrService = QrTargetService(database: database);
    photoService = PhotoTargetService(database: database);
    validator = AlarmChallengeTargetValidator(
      qrTargetService: qrService,
      photoTargetService: photoService,
    );
  });

  tearDown(() async {
    await database.close();
  });

  test('rejects saving alarm with QR or Photo challenge when target is missing',
      () async {
    final now = DateTime(2026, 11, 27, 6, 0);
    final invalidAlarm = Alarm(
      id: 0,
      label: 'Alarm Tanpa Target',
      hour: 6,
      minute: 0,
      challenges: const [
        AlarmChallengeConfig(id: 0, type: ChallengeType.qr, sequenceOrder: 1),
        AlarmChallengeConfig(
          id: 0,
          type: ChallengeType.photo,
          sequenceOrder: 2,
        ),
      ],
      createdAt: now,
      updatedAt: now,
    );

    final check = await validator.validateAlarmBeforeSave(invalidAlarm);
    expect(check.isValid, isFalse);
    expect(check.hasMissingQrTarget, isTrue);
    expect(check.hasMissingPhotoTarget, isTrue);

    await expectLater(
      () => validator.validateAndSaveAlarm(
        alarmRepository: alarmRepo,
        alarm: invalidAlarm,
      ),
      throwsA(isA<AlarmTargetValidationException>()),
    );

    // Ensure nothing was persisted to SQLite
    expect(alarmRepo.alarms, isEmpty);
  });

  test('allows saving alarm once QR & Photo targets are supplied and syncs target tables',
      () async {
    final now = DateTime(2026, 11, 27, 6, 30);
    final validAlarm = Alarm(
      id: 0,
      label: 'Alarm Kamera Valid',
      hour: 6,
      minute: 30,
      challenges: const [
        AlarmChallengeConfig(
          id: 0,
          type: ChallengeType.qr,
          sequenceOrder: 1,
          config: {
            'qrValue': 'WAKEQUEST-QR-BATH-01',
            'qrLabel': 'QR Kamar Mandi',
          },
        ),
        AlarmChallengeConfig(
          id: 0,
          type: ChallengeType.photo,
          sequenceOrder: 2,
          config: {
            'targetLabel': 'toothbrush',
            'displayName': 'Sikat Gigi',
            'confidenceThreshold': 0.70,
          },
        ),
      ],
      createdAt: now,
      updatedAt: now,
    );

    final saved = await validator.validateAndSaveAlarm(
      alarmRepository: alarmRepo,
      alarm: validAlarm,
    );
    expect(saved.id, greaterThan(0));

    final qrRow = await qrService.fetchTargetForAlarm(saved.id);
    final photoRow = await photoService.fetchTargetForAlarm(saved.id);
    expect(qrRow?.qrValue, 'WAKEQUEST-QR-BATH-01');
    expect(photoRow?.targetLabel, 'toothbrush');
    expect(photoRow?.confidenceThreshold, 0.70);
  });
}
