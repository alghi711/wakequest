import 'package:wakequest/core/repositories/quick_alarm_repository.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/alarm_scheduler_port.dart';
import 'package:wakequest/core/services/quick_alarm_recovery_service.dart';

class RescheduleSummary {
  const RescheduleSummary({
    required this.totalChecked,
    required this.rescheduledCount,
    required this.exactCount,
    required this.fallbackCount,
    required this.cancelledCount,
    this.expiredQuickAlarmCount = 0,
  });

  final int totalChecked;
  final int rescheduledCount;
  final int exactCount;
  final int fallbackCount;
  final int cancelledCount;
  final int expiredQuickAlarmCount;
}

class AlarmRescheduleService {
  const AlarmRescheduleService({
    required this.repository,
    required this.scheduler,
  });

  final SqliteAlarmRepository repository;
  final AlarmSchedulerPort scheduler;

  /// Reconciles all alarms in SQLite with the native Android AlarmManager
  /// after device restart, timezone/time changes, or app startup.
  /// Active quick alarms are recovered with their exact target timestamp,
  /// while quick alarms that expired offline are disabled rather than rolled
  /// over to the next day.
  Future<RescheduleSummary> rescheduleAllActive({DateTime? reference}) async {
    final now = reference ?? DateTime.now();
    final alarms = await repository.fetchAllAlarms();
    var rescheduledCount = 0;
    var exactCount = 0;
    var fallbackCount = 0;
    var cancelledCount = 0;
    var expiredQuickAlarmCount = 0;

    final quickRecovery = QuickAlarmRecoveryService(
      alarmRepository: repository,
      quickAlarmRepository: QuickAlarmRepository(alarmRepository: repository),
      scheduler: scheduler,
    );
    final quickOutcome = await quickRecovery.recoverAfterRestart(reference: now);
    rescheduledCount += quickOutcome.restoredRecords.length;
    exactCount += quickOutcome.exactCount;
    fallbackCount += quickOutcome.fallbackCount;
    expiredQuickAlarmCount += quickOutcome.expiredAlarms.length;
    cancelledCount += quickOutcome.expiredAlarms.length;

    for (final alarm in alarms) {
      if (alarm.quickAlarm && alarm.enabled) {
        // Already handled by QuickAlarmRecoveryService above.
        continue;
      }

      if (!alarm.enabled) {
        await scheduler.cancelAlarm(alarm.id);
        cancelledCount++;
        continue;
      }

      final result = await scheduler.scheduleAlarm(alarm);
      if (result.scheduled) {
        rescheduledCount++;
        if (result.exact) {
          exactCount++;
        } else {
          fallbackCount++;
        }
      }
    }

    return RescheduleSummary(
      totalChecked: alarms.length,
      rescheduledCount: rescheduledCount,
      exactCount: exactCount,
      fallbackCount: fallbackCount,
      cancelledCount: cancelledCount,
      expiredQuickAlarmCount: expiredQuickAlarmCount,
    );
  }
}
