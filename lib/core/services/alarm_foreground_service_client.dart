import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/services/native_alarm_scheduler.dart';

class AlarmForegroundStatus {
  const AlarmForegroundStatus({
    required this.isRunning,
    this.activeAlarmId,
    this.activeLabel,
    this.wakeLockHeld = false,
    this.startedAt,
  });

  final bool isRunning;
  final int? activeAlarmId;
  final String? activeLabel;
  final bool wakeLockHeld;
  final DateTime? startedAt;
}

/// Client for starting, inspecting, and stopping the Android
/// `AlarmForegroundService` (mediaPlayback FGS + bounded PARTIAL_WAKE_LOCK).
class AlarmForegroundServiceClient {
  const AlarmForegroundServiceClient({
    MethodChannel? channel,
  }) : _channel = channel ?? NativeAlarmScheduler.defaultChannel;

  final MethodChannel _channel;

  Future<bool> startForegroundAlarm(
    Alarm alarm, {
    int? overrideVolumeStart,
    int? overrideVolumeMax,
  }) async {
    if (kIsWeb) return true;
    try {
      final started = await _channel.invokeMethod<bool>(
        'startAlarmForegroundService',
        <String, Object?>{
          'alarmId': alarm.id,
          'label': alarm.displayLabel,
          'soundSource': alarm.soundSource,
          'soundUri': alarm.soundUri ?? 'sunrise_chime',
          'vibrationPattern': alarm.vibrationPattern,
          'gentleWakeEnabled': alarm.gentleWakeEnabled,
          'volumeStart': overrideVolumeStart ?? alarm.volumeStart,
          'volumeMax': overrideVolumeMax ?? alarm.volumeMax,
        },
      );
      return started ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> stopForegroundAlarm(
    int alarmId, {
    bool emergency = false,
  }) async {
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

  Future<AlarmForegroundStatus> fetchStatus() async {
    if (kIsWeb) {
      return const AlarmForegroundStatus(isRunning: false);
    }
    try {
      final raw = await _channel
          .invokeMapMethod<String, dynamic>('getAlarmForegroundStatus');
      if (raw == null) {
        return const AlarmForegroundStatus(isRunning: false);
      }
      final startedMillis = (raw['startedAtMillis'] as num?)?.toInt();
      return AlarmForegroundStatus(
        isRunning: raw['isRunning'] as bool? ?? false,
        activeAlarmId: raw['activeAlarmId'] as int?,
        activeLabel: raw['activeLabel'] as String?,
        wakeLockHeld: raw['wakeLockHeld'] as bool? ?? false,
        startedAt: startedMillis != null && startedMillis > 0
            ? DateTime.fromMillisecondsSinceEpoch(startedMillis)
            : null,
      );
    } on MissingPluginException {
      return const AlarmForegroundStatus(isRunning: false);
    } on PlatformException {
      return const AlarmForegroundStatus(isRunning: false);
    }
  }
}
