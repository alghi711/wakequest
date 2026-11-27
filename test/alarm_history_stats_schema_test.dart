import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/database_migrations.dart';
import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/models/alarm_log.dart';

void main() {
  sqfliteFfiInit();

  test('migrates SQLite schema v8 -> v9 adding analytics columns and backfilling legacy alarm_logs',
      () async {
    final db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 8,
        onConfigure: DatabaseMigrations.onConfigure,
        onCreate: (db, version) async {
          await DatabaseMigrations.onUpgrade(db, 0, 8);
        },
      ),
    );

    final ts = DateTime(2026, 11, 25, 5, 42);
    final logId = await db.insert(DbTables.alarmLogs, {
      'alarm_label_snapshot': 'Bangun Kerja',
      'scheduled_at': ts.toIso8601String(),
      'fired_at': ts.toIso8601String(),
      'dismissed_at': ts.toIso8601String(),
      'snooze_count': 1,
      'challenge_completed': 1,
      'final_status': 'DISMISSED',
      'created_at': ts.toIso8601String(),
    });

    await DatabaseMigrations.onUpgrade(db, 8, DatabaseMigrations.currentVersion);

    final rows = await db.query(
      DbTables.alarmLogs,
      where: 'id = ?',
      whereArgs: [logId],
    );
    final migrated = AlarmLog.fromDbMap(rows.first);
    expect(migrated.effectiveLocalDate, '2026-11-25');
    expect(migrated.effectiveWakeHour, 5);
    expect(migrated.effectiveWakeMinute, 42);

    // Insert new v9 log with rich analytics columns
    final v9Log = AlarmLog(
      alarmLabelSnapshot: 'Olahraga Pagi',
      scheduledAt: DateTime(2026, 11, 27, 5, 30),
      dismissedAt: DateTime(2026, 11, 27, 5, 35),
      snoozeCount: 0,
      challengeCompleted: true,
      challengesTotal: 2,
      challengesCompletedCount: 2,
      routineCompletionPercent: 100,
      finalStatus: AlarmLogStatus.dismissed,
      createdAt: DateTime(2026, 11, 27, 5, 35),
    );
    final insertedId = await db.insert(DbTables.alarmLogs, v9Log.toDbMap());
    final readBack = AlarmLog.fromDbMap(
      (await db.query(DbTables.alarmLogs, where: 'id = ?', whereArgs: [insertedId]))
          .first,
    );
    expect(readBack.effectiveLocalDate, '2026-11-27');
    expect(readBack.effectiveWakeHour, 5);
    expect(readBack.effectiveWakeMinute, 35);
    expect(readBack.challengesTotal, 2);
    expect(readBack.challengesCompletedCount, 2);
    expect(readBack.routineCompletionPercent, 100);

    await db.close();
  });
}
