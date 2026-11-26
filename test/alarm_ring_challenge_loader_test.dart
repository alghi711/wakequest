import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/repositories/challenge_combination_repository.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/challenges/alarm_ring_challenge_loader.dart';

void main() {
  sqfliteFfiInit();

  late WakeQuestDatabase database;
  late SqliteAlarmRepository alarmRepo;
  late SqliteChallengeCombinationRepository comboRepo;

  setUp(() async {
    database = WakeQuestDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    alarmRepo = SqliteAlarmRepository(database: database);
    await alarmRepo.initialize();
    comboRepo = SqliteChallengeCombinationRepository(database: database);
  });

  tearDown(() async {
    await database.close();
  });

  test('loads ordered challenge combination and hydrates QR target metadata on alarm ring',
      () async {
    final now = DateTime(2026, 11, 26, 6, 0);
    final alarm = await alarmRepo.createAlarmAsync(
      Alarm(
        id: 0,
        label: 'Alarm Pagi',
        hour: 6,
        minute: 0,
        createdAt: now,
        updatedAt: now,
      ),
    );

    await comboRepo.saveCombinationForAlarm(alarm.id, const [
      AlarmChallengeConfig(
        id: 0,
        type: ChallengeType.math,
        difficulty: ChallengeDifficulty.medium,
        sequenceOrder: 1,
      ),
      AlarmChallengeConfig(
        id: 0,
        type: ChallengeType.qr,
        difficulty: ChallengeDifficulty.easy,
        sequenceOrder: 2,
      ),
    ]);

    final db = await database.open();
    await db.insert(DbTables.qrTargets, {
      'alarm_id': alarm.id,
      'qr_value': 'WAKEQUEST-BATHROOM-01',
      'label': 'Kamar Mandi',
      'created_at': now.toIso8601String(),
    });

    final loader = AlarmRingChallengeLoader(
      database: database,
      alarmRepository: alarmRepo,
      nowProvider: () => now,
    );

    final bundle = await loader.loadForRingingAlarm(alarm.id);
    expect(bundle.alarmFoundInDatabase, isTrue);
    expect(bundle.hasChallenges, isTrue);
    expect(bundle.challenges.map((c) => c.type).toList(), [
      ChallengeType.math,
      ChallengeType.qr,
    ]);
    expect(bundle.challenges[1].config['qrValue'], 'WAKEQUEST-BATHROOM-01');
    expect(bundle.challengeSession.totalCount, 2);
  });

  test('falls back safely when QR target is missing or alarm no longer exists in DB',
      () async {
    final now = DateTime(2026, 11, 26, 6, 30);
    final alarm = await alarmRepo.createAlarmAsync(
      Alarm(
        id: 0,
        label: 'QR Belum Diset',
        hour: 6,
        minute: 30,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await comboRepo.saveCombinationForAlarm(alarm.id, const [
      AlarmChallengeConfig(
        id: 0,
        type: ChallengeType.qr,
        sequenceOrder: 1,
      ),
    ]);

    final loader = AlarmRingChallengeLoader(
      database: database,
      alarmRepository: alarmRepo,
      nowProvider: () => now,
    );

    final withFallback = await loader.loadForRingingAlarm(alarm.id);
    expect(withFallback.challenges.first.type, ChallengeType.math);
    expect(withFallback.challenges.first.config['fallbackFrom'], 'QR');
    expect(withFallback.warnings, isNotEmpty);

    final missingAlarm = await loader.loadForRingingAlarm(99999);
    expect(missingAlarm.alarmFoundInDatabase, isFalse);
    expect(missingAlarm.hasChallenges, isFalse);
    expect(missingAlarm.warnings, isNotEmpty);
  });
}
