import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/alarm_reschedule_service.dart';
import 'package:wakequest/core/services/alarm_scheduler_port.dart';

class _TrackingScheduler implements AlarmSchedulerPort {
  _TrackingScheduler({this.exact = true});

  final bool exact;
  final List<int> scheduled = <int>[];
  final List<int> cancelled = <int>[];

  @override
  Future<ScheduleResult> scheduleAlarm(Alarm alarm) async {
    scheduled.add(alarm.id);
    return ScheduleResult(
      scheduled: true,
      exact: exact,
      triggerAt: alarm.nextTriggerDateTime(),
    );
  }

  @override
  Future<ScheduleResult> scheduleAt(Alarm alarm, DateTime triggerAt) async {
    scheduled.add(alarm.id);
    return ScheduleResult(
      scheduled: true,
      exact: exact,
      triggerAt: triggerAt,
    );
  }

  @override
  Future<void> cancelAlarm(int alarmId) async {
    cancelled.add(alarmId);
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

  test('AlarmRescheduleService reschedules active alarms and cancels inactive ones',
      () async {
    final wakeDb = WakeQuestDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    final seedRepo = SqliteAlarmRepository(database: wakeDb);
    await seedRepo.initialize();

    final now = DateTime(2026, 11, 26, 5, 0);
    final a1 = await seedRepo.createAlarmAsync(
      Alarm(
        id: 0,
        label: 'Aktif 1',
        hour: 6,
        minute: 0,
        enabled: true,
        createdAt: now,
        updatedAt: now,
      ),
    );
    final a2 = await seedRepo.createAlarmAsync(
      Alarm(
        id: 0,
        label: 'Nonaktif',
        hour: 7,
        minute: 0,
        enabled: false,
        createdAt: now,
        updatedAt: now,
      ),
    );
    final a3 = await seedRepo.createAlarmAsync(
      Alarm(
        id: 0,
        label: 'Aktif 2',
        hour: 8,
        minute: 0,
        enabled: true,
        createdAt: now,
        updatedAt: now,
      ),
    );

    final bootScheduler = _TrackingScheduler(exact: true);
    final service = AlarmRescheduleService(
      repository: seedRepo,
      scheduler: bootScheduler,
    );

    final summary = await service.rescheduleAllActive();
    expect(summary.totalChecked, 3);
    expect(summary.rescheduledCount, 2);
    expect(summary.exactCount, 2);
    expect(summary.fallbackCount, 0);
    expect(summary.cancelledCount, 1);
    expect(bootScheduler.scheduled, [a1.id, a3.id]);
    expect(bootScheduler.cancelled, [a2.id]);

    await wakeDb.close();
  });
}
