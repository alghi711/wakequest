import 'package:wakequest/core/models/alarm.dart';

class ScheduleResult {
  const ScheduleResult({
    required this.scheduled,
    required this.exact,
    this.triggerAt,
    this.fallbackReason,
  });

  final bool scheduled;
  final bool exact;
  final DateTime? triggerAt;
  final String? fallbackReason;
}

abstract class AlarmSchedulerPort {
  Future<ScheduleResult> scheduleAlarm(Alarm alarm);
  Future<ScheduleResult> scheduleAt(Alarm alarm, DateTime triggerAt);
  Future<void> cancelAlarm(int alarmId);
  Future<bool> stopActiveAlarm(int alarmId, {bool emergency = false});
  Future<void> rescheduleAll(List<Alarm> enabledAlarms);
}

class NoopAlarmScheduler implements AlarmSchedulerPort {
  const NoopAlarmScheduler();

  @override
  Future<ScheduleResult> scheduleAlarm(Alarm alarm) async {
    final trigger = alarm.nextTriggerDateTime();
    return ScheduleResult(
      scheduled: trigger != null,
      exact: false,
      triggerAt: trigger,
      fallbackReason: 'Non-Android / stub scheduler',
    );
  }

  @override
  Future<ScheduleResult> scheduleAt(Alarm alarm, DateTime triggerAt) async {
    return ScheduleResult(
      scheduled: alarm.enabled,
      exact: false,
      triggerAt: triggerAt,
      fallbackReason: 'Non-Android / stub scheduler',
    );
  }

  @override
  Future<void> cancelAlarm(int alarmId) async {}

  @override
  Future<bool> stopActiveAlarm(int alarmId, {bool emergency = false}) async {
    return true;
  }

  @override
  Future<void> rescheduleAll(List<Alarm> enabledAlarms) async {}
}
