import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_log.dart';
import 'package:wakequest/core/repositories/alarm_log_repository.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/alarm_scheduler_port.dart';
import 'package:wakequest/core/services/smart_snooze_service.dart';

class _SpyScheduler implements AlarmSchedulerPort {
  final List<DateTime> scheduledTimes = <DateTime>[];
  final List<int> stoppedAlarmIds = <int>[];

  @override
  Future<void> cancelAlarm(int alarmId) async {}

  @override
  Future<void> rescheduleAll(List<Alarm> alarms) async {}

  @override
  Future<ScheduleResult> scheduleAlarm(Alarm alarm) async =>
      const ScheduleResult(scheduled: true, exact: true);

  @override
  Future<ScheduleResult> scheduleAt(Alarm alarm, DateTime triggerAt) async {
    scheduledTimes.add(triggerAt);
    return ScheduleResult(scheduled: true, exact: true, triggerAt: triggerAt);
  }

  @override
  Future<bool> stopActiveAlarm(int alarmId, {bool emergency = false}) async {
    stoppedAlarmIds.add(alarmId);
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

  test('snoozes alarm up to snoozeMax, updates SQLite log, and rejects beyond limit',
      () async {
    final now = DateTime(2026, 11, 26, 6, 0);
    final created = await alarmRepo.createAlarmAsync(
      Alarm(
        id: 0,
        label: 'Bangun Pagi',
        hour: 6,
        minute: 0,
        snoozeDurationMin: 7,
        snoozeMax: 2,
        createdAt: now,
        updatedAt: now,
      ),
    );

    final service = SmartSnoozeService(
      scheduler: scheduler,
      logRepository: logRepo,
      nowProvider: () => now,
    );

    // 1st snooze
    final first = await service.snoozeAlarm(
      alarm: created,
      currentSnoozeCount: 0,
      currentVolumePercent: 45,
    );
    expect(first.allowed, isTrue);
    expect(first.snoozeUsed, 1);
    expect(first.remainingSnoozes, 1);
    expect(first.snoozeUntil, DateTime(2026, 11, 26, 6, 7));
    expect(first.log, isNotNull);
    expect(first.log!.finalStatus, AlarmLogStatus.snoozed);
    expect(first.log!.snoozeCount, 1);
    expect(scheduler.stoppedAlarmIds, [created.id]);
    expect(scheduler.scheduledTimes, [DateTime(2026, 11, 26, 6, 7)]);

    // 2nd snooze updates the same log row
    final second = await service.snoozeAlarm(
      alarm: created,
      currentSnoozeCount: first.snoozeUsed,
      activeLogId: first.log!.id,
      currentVolumePercent: 60,
    );
    expect(second.allowed, isTrue);
    expect(second.snoozeUsed, 2);
    expect(second.remainingSnoozes, 0);
    expect(second.log!.id, first.log!.id);
    expect(second.log!.snoozeCount, 2);

    // 3rd snooze rejected because quota reached
    final third = await service.snoozeAlarm(
      alarm: created,
      currentSnoozeCount: second.snoozeUsed,
      activeLogId: second.log!.id,
    );
    expect(third.allowed, isFalse);
    expect(third.reason, 'SNOOZE_LIMIT_REACHED');
    expect(third.remainingSnoozes, 0);
    expect(scheduler.scheduledTimes.length, 2);

    expect(await service.totalSnoozesForAlarm(created.id), 2);
  });

  test('rejects snooze immediately when snoozeMax is 0', () async {
    final now = DateTime(2026, 11, 26, 6, 30);
    final noSnoozeAlarm = Alarm(
      id: 99,
      label: 'Tanpa Snooze',
      hour: 6,
      minute: 30,
      snoozeMax: 0,
      createdAt: now,
      updatedAt: now,
    );

    final service = SmartSnoozeService(
      scheduler: scheduler,
      logRepository: logRepo,
      nowProvider: () => now,
    );

    final res = await service.snoozeAlarm(
      alarm: noSnoozeAlarm,
      currentSnoozeCount: 0,
    );
    expect(res.allowed, isFalse);
    expect(res.reason, 'SNOOZE_DISABLED');
    expect(scheduler.scheduledTimes, isEmpty);
  });
}
