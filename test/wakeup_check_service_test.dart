import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_log.dart';
import 'package:wakequest/core/repositories/alarm_log_repository.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/alarm_scheduler_port.dart';
import 'package:wakequest/core/services/wakeup_check_service.dart';

class _RecordingScheduler implements AlarmSchedulerPort {
  final List<(int alarmId, DateTime at, String label)> scheduled = [];
  final List<int> cancelled = [];

  @override
  Future<void> cancelAlarm(int alarmId) async {
    cancelled.add(alarmId);
  }

  @override
  Future<void> rescheduleAll(List<Alarm> alarms) async {}

  @override
  Future<ScheduleResult> scheduleAlarm(Alarm alarm) async =>
      const ScheduleResult(scheduled: true, exact: true);

  @override
  Future<ScheduleResult> scheduleAt(Alarm alarm, DateTime triggerAt) async {
    scheduled.add((alarm.id, triggerAt, alarm.label));
    return ScheduleResult(scheduled: true, exact: true, triggerAt: triggerAt);
  }

  @override
  Future<bool> stopActiveAlarm(int alarmId, {bool emergency = false}) async =>
      true;
}

void main() {
  sqfliteFfiInit();

  late WakeQuestDatabase database;
  late SqliteAlarmRepository alarmRepo;
  late SqliteAlarmLogRepository logRepo;
  late _RecordingScheduler scheduler;

  setUp(() async {
    database = WakeQuestDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    scheduler = _RecordingScheduler();
    alarmRepo = SqliteAlarmRepository(database: database, scheduler: scheduler);
    await alarmRepo.initialize();
    logRepo = SqliteAlarmLogRepository(database: database);
  });

  tearDown(() async {
    await database.close();
  });

  test('schedules Wake-up Check using isolated requestId and confirms awake',
      () async {
    var clock = DateTime(2026, 11, 26, 6, 10);
    final alarm = await alarmRepo.createAlarmAsync(
      Alarm(
        id: 0,
        label: 'Kerja Pagi',
        hour: 6,
        minute: 10,
        wakeupCheckDelayMin: 5,
        createdAt: clock,
        updatedAt: clock,
      ),
    );
    final baseLog = await logRepo.insertLog(
      AlarmLog(
        alarmId: alarm.id,
        alarmLabelSnapshot: alarm.displayLabel,
        scheduledAt: clock,
        firedAt: clock,
        dismissedAt: clock,
        challengeCompleted: true,
        finalStatus: AlarmLogStatus.dismissed,
        createdAt: clock,
      ),
    );

    final service = WakeUpCheckService(
      scheduler: scheduler,
      logRepository: logRepo,
      nowProvider: () => clock,
    );

    final sched = await service.scheduleWakeUpCheck(
      alarm: alarm,
      logId: baseLog.id,
    );
    expect(sched.scheduled, isTrue);
    expect(sched.requestId, WakeUpCheckService.requestIdForAlarm(alarm.id));
    expect(sched.scheduledFor, DateTime(2026, 11, 26, 6, 15));
    expect(scheduler.scheduled.last.$1, sched.requestId);

    clock = DateTime(2026, 11, 26, 6, 15, 20);
    final confirmed = await service.confirmAwake(
      alarmId: alarm.id,
      logId: baseLog.id,
    );
    expect(confirmed.confirmedAwake, isTrue);
    expect(confirmed.reRingTriggered, isFalse);
    expect(confirmed.log!.wakeUpCheckPassed, isTrue);
    expect(confirmed.log!.wakeUpCheckConfirmedAt, clock);
    expect(scheduler.cancelled, contains(sched.requestId));
  });

  test('triggers re-ring and marks WAKEUP_CHECK_FAILED on confirmation timeout',
      () async {
    final clock = DateTime(2026, 11, 26, 7, 0);
    final alarm = await alarmRepo.createAlarmAsync(
      Alarm(
        id: 0,
        label: 'Kuliah',
        hour: 7,
        minute: 0,
        wakeupCheckDelayMin: 3,
        createdAt: clock,
        updatedAt: clock,
      ),
    );
    final baseLog = await logRepo.insertLog(
      AlarmLog(
        alarmId: alarm.id,
        alarmLabelSnapshot: alarm.displayLabel,
        scheduledAt: clock,
        firedAt: clock,
        dismissedAt: clock,
        finalStatus: AlarmLogStatus.dismissed,
        createdAt: clock,
      ),
    );

    final service = WakeUpCheckService(
      scheduler: scheduler,
      logRepository: logRepo,
      nowProvider: () => clock,
    );

    final timeout = await service.handleTimeoutReRing(
      alarm: alarm,
      logId: baseLog.id,
    );
    expect(timeout.confirmedAwake, isFalse);
    expect(timeout.reRingTriggered, isTrue);
    expect(timeout.log!.wakeUpCheckPassed, isFalse);
    expect(timeout.log!.finalStatus, AlarmLogStatus.wakeUpCheckFailed);
    expect(scheduler.scheduled.last.$2, DateTime(2026, 11, 26, 7, 0, 5));
  });

  test('skips scheduling when wakeupCheckDelayMin is 0', () async {
    final clock = DateTime(2026, 11, 26, 8, 0);
    final alarm = Alarm(
      id: 42,
      label: 'Santai',
      hour: 8,
      minute: 0,
      wakeupCheckDelayMin: 0,
      createdAt: clock,
      updatedAt: clock,
    );
    final service = WakeUpCheckService(
      scheduler: scheduler,
      logRepository: logRepo,
      nowProvider: () => clock,
    );

    final res = await service.scheduleWakeUpCheck(alarm: alarm);
    expect(res.scheduled, isFalse);
    expect(res.reason, 'WAKEUP_CHECK_DISABLED');
    expect(scheduler.scheduled, isEmpty);
  });
}
