import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/database_migrations.dart';
import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/models/alarm_log.dart';
import 'package:wakequest/core/repositories/alarm_challenge_repository.dart';
import 'package:wakequest/core/repositories/alarm_log_repository.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';

void main() {
  sqfliteFfiInit();

  test('migrates SQLite schema v3 -> v4 with challenge config & attempt telemetry columns',
      () async {
    final db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 3,
        onConfigure: DatabaseMigrations.onConfigure,
        onCreate: (db, version) async {
          await DatabaseMigrations.onUpgrade(db, 0, 3);
        },
      ),
    );

    await DatabaseMigrations.onUpgrade(db, 3, DatabaseMigrations.currentVersion);

    final acCols = (await db.rawQuery('PRAGMA table_info(${DbTables.alarmChallenges})'))
        .map((r) => r['name'] as String)
        .toSet();
    expect(
      acCols,
      containsAll(<String>['updated_at', 'time_limit_sec', 'max_attempts']),
    );

    final caCols = (await db.rawQuery('PRAGMA table_info(${DbTables.challengeAttempts})'))
        .map((r) => r['name'] as String)
        .toSet();
    expect(
      caCols,
      containsAll(<String>['alarm_challenge_id', 'difficulty', 'duration_ms']),
    );

    await db.close();
  });

  test('SqliteAlarmChallengeRepository persists ordered configs and challenge attempts',
      () async {
    final database = WakeQuestDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    final alarmRepo = SqliteAlarmRepository(database: database);
    await alarmRepo.initialize();
    final challengeRepo = SqliteAlarmChallengeRepository(database: database);
    final logRepo = SqliteAlarmLogRepository(database: database);

    final catalog = await challengeRepo.fetchCatalog();
    expect(catalog.length, 6);
    expect(catalog.map((e) => e.type), contains(ChallengeType.math));
    expect(catalog.map((e) => e.type), contains(ChallengeType.puzzle));

    final now = DateTime(2026, 11, 26, 6, 0);
    final alarm = await alarmRepo.createAlarmAsync(
      Alarm(
        id: 0,
        label: 'Alarm Tantangan',
        hour: 6,
        minute: 0,
        createdAt: now,
        updatedAt: now,
      ),
    );

    final saved = await challengeRepo.replaceForAlarm(alarm.id, const [
      AlarmChallengeConfig(
        id: 0,
        type: ChallengeType.math,
        difficulty: ChallengeDifficulty.hard,
        sequenceOrder: 5,
        config: {'problemCount': 3, 'timeLimitSec': 90, 'maxAttempts': 5},
      ),
      AlarmChallengeConfig(
        id: 0,
        type: ChallengeType.typing,
        difficulty: ChallengeDifficulty.medium,
        sequenceOrder: 2,
        isRequired: false,
        config: {'caseSensitive': false},
      ),
    ]);

    expect(saved, hasLength(2));
    expect(saved[0].type, ChallengeType.math);
    expect(saved[0].sequenceOrder, 1);
    expect(saved[0].difficulty, ChallengeDifficulty.hard);
    expect(saved[0].config['timeLimitSec'], 90);
    expect(saved[0].config['maxAttempts'], 5);
    expect(saved[1].type, ChallengeType.typing);
    expect(saved[1].sequenceOrder, 2);
    expect(saved[1].isRequired, isFalse);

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

    final attempt = await challengeRepo.insertAttempt(
      ChallengeAttemptRecord(
        alarmLogId: log.id,
        challengeType: ChallengeType.math,
        alarmChallengeId: saved[0].id,
        difficulty: ChallengeDifficulty.hard,
        startedAt: now,
        completedAt: now.add(const Duration(seconds: 12)),
        success: true,
        attemptNo: 1,
        durationMs: 12000,
      ),
    );
    expect(attempt.id, greaterThan(0));

    final attempts = await challengeRepo.fetchAttemptsByLogId(log.id);
    expect(attempts, hasLength(1));
    expect(attempts.first.challengeType, ChallengeType.math);
    expect(attempts.first.difficulty, ChallengeDifficulty.hard);
    expect(attempts.first.durationMs, 12000);
    expect(attempts.first.success, isTrue);

    await database.close();
  });
}
