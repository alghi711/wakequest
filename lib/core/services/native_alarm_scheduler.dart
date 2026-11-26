import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/services/alarm_scheduler_port.dart';
import 'package:wakequest/core/services/next_alarm_calculator.dart';

class NativeAlarmScheduler implements AlarmSchedulerPort {
  const NativeAlarmScheduler({
    MethodChannel? channel,
    this.nowProvider,
  }) : _channel = channel ?? defaultChannel;

  static const MethodChannel defaultChannel = MethodChannel(
    'com.wakequest.wakequest/alarm_scheduler',
  );

  final MethodChannel _channel;
  final DateTime Function()? nowProvider;

  DateTime _now() => nowProvider?.call() ?? DateTime.now();

  Future<bool> canScheduleExactAlarms() async {
    if (kIsWeb) return false;
    try {
      final result = await _channel.invokeMethod<bool>('canScheduleExactAlarms');
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<ScheduleResult> scheduleAlarm(Alarm alarm) async {
    if (!alarm.enabled) {
      await cancelAlarm(alarm.id);
      return const ScheduleResult(
        scheduled: false,
        exact: false,
        fallbackReason: 'ALARM_DISABLED',
      );
    }

    final trigger = NextAlarmCalculator.computeNextTrigger(alarm, _now());
    if (trigger == null) {
      await cancelAlarm(alarm.id);
      return const ScheduleResult(
        scheduled: false,
        exact: false,
        fallbackReason: 'NO_VALID_TRIGGER',
      );
    }

    return scheduleAt(alarm, trigger);
  }

  @override
  Future<ScheduleResult> scheduleAt(Alarm alarm, DateTime triggerAt) async {
    if (!alarm.enabled) {
      await cancelAlarm(alarm.id);
      return const ScheduleResult(
        scheduled: false,
        exact: false,
        fallbackReason: 'ALARM_DISABLED',
      );
    }

    if (kIsWeb) {
      return ScheduleResult(
        scheduled: false,
        exact: false,
        triggerAt: triggerAt,
        fallbackReason: 'WEB_PREVIEW_UNSUPPORTED',
      );
    }

    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'scheduleAlarm',
        <String, Object?>{
          'alarmId': alarm.id,
          'triggerAtMillis': triggerAt.millisecondsSinceEpoch,
          'label': alarm.displayLabel,
          'soundSource': alarm.soundSource,
          'soundUri': alarm.soundUri ?? 'sunrise_chime',
          'vibrationPattern': alarm.vibrationPattern,
          'gentleWakeEnabled': alarm.gentleWakeEnabled,
          'volumeStart': alarm.volumeStart,
          'volumeMax': alarm.volumeMax,
          'quickAlarm': alarm.quickAlarm,
          'repeatEnabled': alarm.repeatEnabled,
          'hour': alarm.hour,
          'minute': alarm.minute,
          'daysOfWeek': alarm.daysOfWeek,
        },
      );
      return ScheduleResult(
        scheduled: raw?['scheduled'] as bool? ?? false,
        exact: raw?['exact'] as bool? ?? false,
        triggerAt: triggerAt,
        fallbackReason: raw?['fallbackReason'] as String?,
      );
    } on MissingPluginException {
      return ScheduleResult(
        scheduled: false,
        exact: false,
        triggerAt: triggerAt,
        fallbackReason: 'PLUGIN_UNAVAILABLE',
      );
    } on PlatformException catch (e) {
      return ScheduleResult(
        scheduled: false,
        exact: false,
        triggerAt: triggerAt,
        fallbackReason: e.code,
      );
    }
  }

  @override
  Future<void> cancelAlarm(int alarmId) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<bool>(
        'cancelAlarm',
        <String, Object?>{'alarmId': alarmId},
      );
    } on MissingPluginException {
      // Safe no-op on platforms without Android AlarmManager channel.
    } on PlatformException {
      // Ignored to avoid crashing UI flows if system cancels fail.
    }
  }

  @override
  Future<bool> stopActiveAlarm(int alarmId, {bool emergency = false}) async {
    if (kIsWeb) return true;
    try {
      final stopped = await _channel.invokeMethod<bool>(
        'stopActiveAlarm',
        <String, Object?>{
          'alarmId': alarmId,
          'emergency': emergency,
        },
      );
      return stopped ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<void> rescheduleAll(List<Alarm> alarms) async {
    for (final alarm in alarms) {
      if (alarm.enabled) {
        await scheduleAlarm(alarm);
      } else {
        await cancelAlarm(alarm.id);
      }
    }
  }
}
