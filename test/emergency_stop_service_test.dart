import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_log.dart';
import 'package:wakequest/core/repositories/alarm_log_repository.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/alarm_scheduler_port.dart';
import 'package:wakequest/core/services/emergency_stop_service.dart';
import 'package:wakequest/core/services/wakeup_check_service.dart';

class _SpyScheduler implements AlarmSchedulerPort {
  final List<(int alarmId, bool emergency)> stopped = [];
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
  Future<ScheduleResult> scheduleAt(Alarm alarm, DateTime triggerAt) async =>
      ScheduleResult(scheduled: true, exact: true, triggerAt: triggerAt);

  @override
  Future<bool> stopActiveAlarm(int alarmId, {bool emergency = false}) async {
    stopped.add((alarmId, emergency));
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late WakeQuestDatabase database;
  late SqliteAlarmRepository alarmRepo;
  late SqliteAlarmLogRepository logRepo;
  late _SpyScheduler scheduler;

  setUp(() async {
    database = WakeQuestDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    scheduler = _SpyScheduler();
    alarmRepo = SqliteAlarmRepository(database: database, scheduler: scheduler);
    await alarmRepo.initialize();
    logRepo = SqliteAlarmLogRepository(database: database);
  });

  tearDown(() async {
    await database.close();
  });

  test('triggers unconditional Emergency Stop, cancels Wake-up Check, and logs to SQLite',
      () async {
    final now = DateTime(2026, 11, 26, 5, 45);
    final alarm = await alarmRepo.createAlarmAsync(
      Alarm(
        id: 0,
        label: 'Alarm Darurat',
        hour: 5,
        minute: 45,
        repeatEnabled: true,
        daysOfWeek: const [1, 2, 3, 4, 5],
        createdAt: now,
        updatedAt: now,
      ),
    );

    final service = EmergencyStopService(
      scheduler: scheduler,
      logRepository: logRepo,
      nowProvider: () => now,
    );

    final result = await service.triggerEmergencyStop(
      alarm: alarm,
      snoozeCount: 1,
      challengeAttempts: 2,
      finalVolumePercent: 65,
    );

    expect(result.stopped, isTrue);
    expect(result.cancelledPendingWakeUpCheck, isTrue);
    // Repeating alarm keeps its recurring schedule slot, only cancels wake-up check
    expect(result.cancelledOneShotSchedule, isFalse);
    expect(scheduler.stopped, [(alarm.id, true)]);
    expect(
      scheduler.cancelled,
      contains(WakeUpCheckService.requestIdForAlarm(alarm.id)),
    );
    expect(scheduler.cancelled, isNot(contains(alarm.id)));

    expect(result.log.emergencyStopped, isTrue);
    expect(result.log.challengeCompleted, isFalse);
    expect(result.log.finalStatus, AlarmLogStatus.emergencyStopped);
    expect(result.log.snoozeCount, 1);
    expect(result.log.challengeAttempts, 2);
    expect(result.log.finalVolumePercent, 65);

    final history = await service.fetchEmergencyStopHistory();
    expect(history, hasLength(1));
    expect(history.first.id, result.log.id);
  });

  test('cancels one-shot/quick alarm schedule and updates existing active log',
      () async {
    final now = DateTime(2026, 11, 26, 14, 0);
    final quick = await alarmRepo.createAlarmAsync(
      Alarm(
        id: 0,
        label: 'Power Nap',
        hour: 14,
        minute: 20,
        repeatEnabled: false,
        quickAlarm: true,
        createdAt: now,
        updatedAt: now,
      ),
    );
    final activeLog = await logRepo.insertLog(
      AlarmLog(
        alarmId: quick.id,
        alarmLabelSnapshot: quick.displayLabel,
        scheduledAt: now,
        firedAt: now,
        snoozeCount: 1,
        finalStatus: AlarmLogStatus.ringing,
        createdAt: now,
      ),
    );

    final service = EmergencyStopService(
      scheduler: scheduler,
      logRepository: logRepo,
      nowProvider: () => now,
    );

    final result = await service.triggerEmergencyStop(
      alarm: quick,
      activeLogId: activeLog.id,
    );

    expect(result.cancelledOneShotSchedule, isTrue);
    expect(scheduler.cancelled, contains(quick.id));
    expect(result.log.id, activeLog.id);
    expect(result.log.finalStatus, AlarmLogStatus.emergencyStopped);
    expect(result.log.emergencyStopped, isTrue);
    expect(result.log.snoozeCount, 1);
  });
}
