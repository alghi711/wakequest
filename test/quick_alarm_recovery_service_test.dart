import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/database_migrations.dart';
import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/quick_alarm_request.dart';
import 'package:wakequest/core/repositories/quick_alarm_repository.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/alarm_reschedule_service.dart';
import 'package:wakequest/core/services/alarm_scheduler_port.dart';
import 'package:wakequest/core/services/quick_alarm_recovery_service.dart';
import 'package:wakequest/core/services/quick_alarm_scheduler_service.dart';

class _RecordingRestartScheduler implements AlarmSchedulerPort {
  final Map<int, DateTime> scheduledAtById = <int, DateTime>{};
  final List<int> scheduledRegularIds = <int>[];
  final List<int> cancelledIds = <int>[];

  @override
  Future<ScheduleResult> scheduleAlarm(Alarm alarm) async {
    scheduledRegularIds.add(alarm.id);
    return ScheduleResult(
      scheduled: true,
      exact: true,
      triggerAt: alarm.nextTriggerDateTime(),
    );
  }

  @override
  Future<ScheduleResult> scheduleAt(Alarm alarm, DateTime triggerAt) async {
    scheduledAtById[alarm.id] = triggerAt;
    return ScheduleResult(
      scheduled: true,
      exact: true,
      triggerAt: triggerAt,
    );
  }

  @override
  Future<void> cancelAlarm(int alarmId) async {
    cancelledIds.add(alarmId);
  }

  @override
  Future<bool> stopActiveAlarm(int alarmId, {bool emergency = false}) async {
    return true;
  }

  @override
  Future<void> rescheduleAll(List<Alarm> enabledAlarms) async {
    for (final alarm in enabledAlarms) {
      await scheduleAlarm(alarm);
    }
  }
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  group('QuickAlarmRecoveryService & restart reconciliation', () {
    test(
        'restores upcoming quick alarms with exact quickTargetAt and expires offline-missed quick alarms',
        () async {
      final createdAt = DateTime(2026, 11, 26, 13, 0, 15);
      final wakeDb = WakeQuestDatabase(
        factory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      final scheduler = _RecordingRestartScheduler();
      final alarmRepo = SqliteAlarmRepository(
        database: wakeDb,
        scheduler: scheduler,
      );
      await alarmRepo.initialize();

      final quickRepo = QuickAlarmRepository(alarmRepository: alarmRepo);
      final quickScheduler = QuickAlarmSchedulerService(
        repository: quickRepo,
        scheduler: scheduler,
      );

      // 1. Short quick alarm: expires at 13:10:15
      final shortQuick = await quickScheduler.scheduleQuickAlarm(
        const QuickAlarmDraft(durationMinutes: 10, label: 'Teh Hangat'),
        reference: createdAt,
      );
      // 2. Long quick alarm: expires at 14:30:15
      final longQuick = await quickScheduler.scheduleQuickAlarm(
        const QuickAlarmDraft(durationMinutes: 90, label: 'Power Nap'),
        reference: createdAt,
      );
      // 3. Regular active alarm at 06:00
      final regularActive = await alarmRepo.createAlarmAsync(
        Alarm(
          id: 0,
          label: 'Bangun Pagi',
          hour: 6,
          minute: 0,
          daysOfWeek: const [1, 2, 3, 4, 5],
          repeatEnabled: true,
          enabled: true,
          createdAt: createdAt,
          updatedAt: createdAt,
        ),
      );
      // 4. Regular disabled alarm
      final regularDisabled = await alarmRepo.createAlarmAsync(
        Alarm(
          id: 0,
          label: 'Cadangan',
          hour: 8,
          minute: 0,
          enabled: false,
          createdAt: createdAt,
          updatedAt: createdAt,
        ),
      );

      // Simulate device restart at 13:25:00 (shortQuick expired; longQuick still future!)
      scheduler.scheduledAtById.clear();
      scheduler.scheduledRegularIds.clear();
      scheduler.cancelledIds.clear();

      final restartNow = DateTime(2026, 11, 26, 13, 25, 0);
      final rescheduleService = AlarmRescheduleService(
        repository: alarmRepo,
        scheduler: scheduler,
      );
      final summary = await rescheduleService.rescheduleAllActive(
        reference: restartNow,
      );

      expect(summary.totalChecked, 4);
      expect(summary.rescheduledCount, 2); // longQuick + regularActive
      expect(summary.expiredQuickAlarmCount, 1); // shortQuick
      expect(summary.cancelledCount, 2); // shortQuick + regularDisabled

      // Upcoming quick alarm restored at exact persisted timestamp
      expect(
        scheduler.scheduledAtById[longQuick.record.alarm.id],
        DateTime(2026, 11, 26, 14, 30, 15),
      );
      // Regular active alarm rescheduled
      expect(scheduler.scheduledRegularIds, contains(regularActive.id));
      // Expired quick alarm disabled in SQLite & cancelled natively
      final reloadedShort =
          await alarmRepo.fetchAlarmById(shortQuick.record.alarm.id);
      expect(reloadedShort?.enabled, isFalse);
      expect(scheduler.cancelledIds, contains(shortQuick.record.alarm.id));
      expect(scheduler.cancelledIds, contains(regularDisabled.id));

      // Expired quick alarm logged in alarm_logs with EXPIRED_OFFLINE
      final db = await wakeDb.open();
      final logs = await db.query(
        DbTables.alarmLogs,
        where: 'alarm_id = ? AND final_status = ?',
        whereArgs: [shortQuick.record.alarm.id, 'EXPIRED_OFFLINE'],
      );
      expect(logs.length, 1);

      // Running recovery again does NOT duplicate EXPIRED_OFFLINE log rows
      final recovery = QuickAlarmRecoveryService(
        alarmRepository: alarmRepo,
        quickAlarmRepository: quickRepo,
        scheduler: scheduler,
      );
      final secondRun = await recovery.recoverAfterRestart(reference: restartNow);
      expect(secondRun.expiredAlarms, isEmpty);
      expect(secondRun.restoredRecords.length, 1);

      final logsAfter = await db.query(
        DbTables.alarmLogs,
        where: 'alarm_id = ? AND final_status = ?',
        whereArgs: [shortQuick.record.alarm.id, 'EXPIRED_OFFLINE'],
      );
      expect(logsAfter.length, 1);

      await wakeDb.close();
    });

    test('SQLite migration v1 -> v2 adds quick_target_at preserving existing rows',
        () async {
      final db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 1,
          onConfigure: DatabaseMigrations.onConfigure,
          onCreate: (db, version) async {
            await DatabaseMigrations.onUpgrade(db, 0, 1);
          },
        ),
      );
      final nowIso = DateTime(2026, 11, 26, 9, 0).toIso8601String();
      await db.insert(DbTables.alarms, {
        'label': 'Legacy Quick Alarm',
        'hour': 9,
        'minute': 30,
        'quick_alarm': 1,
        'enabled': 1,
        'created_at': nowIso,
        'updated_at': nowIso,
      });

      // Upgrade v1 -> v2
      await DatabaseMigrations.onUpgrade(db, 1, DatabaseMigrations.currentVersion);

      final columns = await db.rawQuery('PRAGMA table_info(${DbTables.alarms})');
      final columnNames = columns.map((c) => c['name'] as String).toSet();
      expect(columnNames, contains('quick_target_at'));

      final rows = await db.query(DbTables.alarms);
      expect(rows.length, 1);
      expect(rows.first['label'], 'Legacy Quick Alarm');
      expect(rows.first['quick_target_at'], isNull);

      await db.close();
    });
  });
}
