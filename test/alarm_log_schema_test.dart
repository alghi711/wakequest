import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/database_migrations.dart';
import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_log.dart';
import 'package:wakequest/core/repositories/alarm_log_repository.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  group('SQLite alarm_logs schema v3 & SqliteAlarmLogRepository', () {
    test('migrates v2 -> v3 adding history metadata columns and indexes',
        () async {
      final db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 2,
          onConfigure: DatabaseMigrations.onConfigure,
          onCreate: (db, version) async {
            await DatabaseMigrations.onUpgrade(db, 0, 2);
          },
        ),
      );

      await DatabaseMigrations.onUpgrade(db, 2, DatabaseMigrations.currentVersion);

      final cols = await db.rawQuery('PRAGMA table_info(${DbTables.alarmLogs})');
      final colNames = cols.map((r) => r['name'] as String).toSet();
      expect(
        colNames,
        containsAll([
          'alarm_label_snapshot',
          'wakeup_check_scheduled_at',
          'wakeup_check_confirmed_at',
          'final_volume_percent',
        ]),
      );

      final indexes = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'index' AND tbl_name = '${DbTables.alarmLogs}'",
      );
      final idxNames = indexes.map((r) => r['name'] as String).toSet();
      expect(idxNames, contains('idx_alarm_logs_status_created'));
      expect(idxNames, contains('idx_alarm_logs_dismissed_at'));

      await db.close();
    });

    test(
        'inserts, updates, queries alarm_logs, and preserves history when parent alarm is deleted',
        () async {
      final wakeDb = WakeQuestDatabase(
        factory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      final alarmRepo = SqliteAlarmRepository(database: wakeDb);
      await alarmRepo.initialize();
      final logRepo = SqliteAlarmLogRepository(database: wakeDb);

      final now = DateTime(2026, 11, 26, 5, 30, 0);
      final alarm = await alarmRepo.createAlarmAsync(
        Alarm(
          id: 0,
          label: 'Bangun Subuh',
          hour: 5,
          minute: 30,
          createdAt: now,
          updatedAt: now,
        ),
      );

      final inserted = await logRepo.insertLog(
        AlarmLog(
          alarmId: alarm.id,
          alarmLabelSnapshot: alarm.displayLabel,
          scheduledAt: now,
          firedAt: now,
          finalStatus: AlarmLogStatus.ringing,
          finalVolumePercent: 20,
          createdAt: now,
        ),
      );
      expect(inserted.id, greaterThan(0));

      final updated = await logRepo.updateLog(
        inserted.copyWith(
          dismissedAt: now.add(const Duration(minutes: 2)),
          snoozeCount: 1,
          challengeCompleted: true,
          challengeAttempts: 2,
          wakeUpCheckScheduledAt: now.add(const Duration(minutes: 7)),
          wakeUpCheckConfirmedAt: now.add(const Duration(minutes: 7, seconds: 10)),
          wakeUpCheckPassed: true,
          finalVolumePercent: 65,
          finalStatus: AlarmLogStatus.dismissed,
        ),
      );
      expect(updated.finalStatus, AlarmLogStatus.dismissed);

      final byStatus = await logRepo.fetchRecent(status: AlarmLogStatus.dismissed);
      expect(byStatus.length, 1);
      expect(byStatus.first.finalVolumePercent, 65);
      expect(byStatus.first.wakeUpCheckPassed, isTrue);

      // Deleting parent alarm sets alarm_id = NULL while keeping snapshot history intact
      await alarmRepo.deleteAlarmAsync(alarm.id);
      final preserved = await logRepo.fetchById(inserted.id);
      expect(preserved, isNotNull);
      expect(preserved!.alarmId, isNull);
      expect(preserved.alarmLabelSnapshot, 'Bangun Subuh');

      await wakeDb.close();
    });
  });
}
