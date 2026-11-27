import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/photo_target_service.dart';

void main() {
  sqfliteFfiInit();

  late WakeQuestDatabase database;
  late SqliteAlarmRepository alarmRepo;
  late PhotoTargetService service;

  setUp(() async {
    database = WakeQuestDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    alarmRepo = SqliteAlarmRepository(database: database);
    await alarmRepo.initialize();
    service = PhotoTargetService(
      database: database,
      nowProvider: () => DateTime(2026, 11, 27, 6, 30),
    );
  });

  tearDown(() async {
    await database.close();
  });

  test('saves, fetches, updates threshold, replaces, and deletes photo target per alarm',
      () async {
    final now = DateTime(2026, 11, 27, 6, 30);
    final alarm = await alarmRepo.createAlarmAsync(
      Alarm(
        id: 0,
        label: 'Alarm Foto',
        hour: 6,
        minute: 30,
        createdAt: now,
        updatedAt: now,
      ),
    );

    final saved = await service.saveTargetForAlarm(
      alarmId: alarm.id,
      targetLabel: 'CUP',
      displayName: 'Cangkir / Gelas',
      confidenceThreshold: 0.99, // clamped to 0.95
      fallbackChallengeType: ChallengeType.typing,
    );
    expect(saved.targetLabel, 'cup');
    expect(saved.confidenceThreshold, 0.95);
    expect(saved.fallbackChallengeType, ChallengeType.typing);

    final updated = await service.updateConfidenceThreshold(
      alarmId: alarm.id,
      threshold: 0.72,
    );
    expect(updated?.confidenceThreshold, 0.72);

    // Replace with Toothbrush
    await service.saveTargetForAlarm(
      alarmId: alarm.id,
      targetLabel: 'toothbrush',
      displayName: 'Sikat Gigi',
      confidenceThreshold: 0.65,
    );
    final active = await service.fetchAllActiveTargets();
    expect(active, hasLength(1));
    expect(active.first.targetLabel, 'toothbrush');
    expect(PhotoTargetService.synonymsFor('cup'), contains('mug'));

    expect(await service.removeTargetForAlarm(alarm.id), isTrue);
    expect(await service.fetchTargetForAlarm(alarm.id), isNull);
  });
}
