import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/alarm_scheduler_port.dart';

class RescheduleSummary {
  const RescheduleSummary({
    required this.totalChecked,
    required this.rescheduledCount,
    required this.exactCount,
    required this.fallbackCount,
    required this.cancelledCount,
  });

  final int totalChecked;
  final int rescheduledCount;
  final int exactCount;
  final int fallbackCount;
  final int cancelledCount;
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
  Future<RescheduleSummary> rescheduleAllActive() async {
    final alarms = await repository.fetchAllAlarms();
    var rescheduledCount = 0;
    var exactCount = 0;
    var fallbackCount = 0;
    var cancelledCount = 0;

    for (final alarm in alarms) {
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
    );
  }
}
