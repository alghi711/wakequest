import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_log.dart';
import 'package:wakequest/core/repositories/alarm_log_repository.dart';
import 'package:wakequest/core/services/native_alarm_scheduler.dart';

class FullScreenNotificationResult {
  const FullScreenNotificationResult({
    required this.shown,
    required this.usedFullScreenIntent,
    required this.emergencyActionAttached,
    this.fallbackAdvisory,
  });

  final bool shown;
  final bool usedFullScreenIntent;
  final bool emergencyActionAttached;
  final String? fallbackAdvisory;
}

class PendingAlarmLaunch {
  const PendingAlarmLaunch({
    required this.alarmId,
    required this.label,
    required this.fullScreenGranted,
  });

  final int alarmId;
  final String label;
  final bool fullScreenGranted;
}

class BackgroundEmergencyStopEvent {
  const BackgroundEmergencyStopEvent({
    required this.alarmId,
    required this.stoppedAt,
  });

  final int alarmId;
  final DateTime stoppedAt;
}

/// Bridges Flutter with Android's high-priority full-screen alarm notification,
/// lock-screen launch payload, and Emergency Stop notification action.
class FullScreenNotificationService {
  const FullScreenNotificationService({
    MethodChannel? channel,
  }) : _channel = channel ?? NativeAlarmScheduler.defaultChannel;

  final MethodChannel _channel;

  Future<bool> canUseFullScreenIntent() async {
    if (kIsWeb) return true;
    try {
      final result =
          await _channel.invokeMethod<bool>('canUseFullScreenIntent');
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<FullScreenNotificationResult> showAlarmNotification(
    Alarm alarm,
  ) async {
    if (kIsWeb) {
      return const FullScreenNotificationResult(
        shown: true,
        usedFullScreenIntent: false,
        emergencyActionAttached: true,
        fallbackAdvisory: 'Pratinjau web menggunakan tampilan layar langsung.',
      );
    }

    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'triggerFullScreenNotification',
        <String, Object?>{
          'alarmId': alarm.id,
          'label': alarm.displayLabel,
          'vibrationPattern': alarm.vibrationPattern,
        },
      );
      final shown = raw?['shown'] as bool? ?? false;
      final fullScreen = raw?['usedFullScreenIntent'] as bool? ?? false;
      final emergency = raw?['emergencyActionAttached'] as bool? ?? true;
      return FullScreenNotificationResult(
        shown: shown,
        usedFullScreenIntent: fullScreen,
        emergencyActionAttached: emergency,
        fallbackAdvisory: !fullScreen
            ? 'Izin Full-Screen Intent tidak aktif; menggunakan notifikasi prioritas tinggi dengan tombol Hentikan Darurat.'
            : null,
      );
    } on MissingPluginException {
      return const FullScreenNotificationResult(
        shown: false,
        usedFullScreenIntent: false,
        emergencyActionAttached: false,
        fallbackAdvisory: 'Saluran notifikasi native Android tidak tersedia.',
      );
    } on PlatformException {
      return const FullScreenNotificationResult(
        shown: false,
        usedFullScreenIntent: false,
        emergencyActionAttached: false,
        fallbackAdvisory: 'Gagal memicu notifikasi alarm native.',
      );
    }
  }

  Future<PendingAlarmLaunch?> consumePendingAlarmLaunch() async {
    if (kIsWeb) return null;
    try {
      final raw = await _channel
          .invokeMapMethod<String, dynamic>('getPendingAlarmLaunch');
      if (raw == null) return null;
      final alarmId = raw['alarmId'] as int? ?? -1;
      if (alarmId <= 0) return null;
      return PendingAlarmLaunch(
        alarmId: alarmId,
        label: raw['label'] as String? ?? 'Alarm',
        fullScreenGranted: raw['fullScreenGranted'] as bool? ?? true,
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<BackgroundEmergencyStopEvent?> consumeBackgroundEmergencyStop() async {
    if (kIsWeb) return null;
    try {
      final raw = await _channel
          .invokeMapMethod<String, dynamic>('consumeLastEmergencyStopEvent');
      if (raw == null) return null;
      final alarmId = raw['alarmId'] as int? ?? -1;
      final atMillis = (raw['stoppedAtMillis'] as num?)?.toInt() ?? -1;
      if (alarmId <= 0 || atMillis <= 0) return null;
      return BackgroundEmergencyStopEvent(
        alarmId: alarmId,
        stoppedAt: DateTime.fromMillisecondsSinceEpoch(atMillis),
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Reconciles an Emergency Stop tapped directly on the Android notification
  /// shade into SQLite `alarm_logs` so history remains complete.
  Future<AlarmLog?> reconcileBackgroundEmergencyStop(
    SqliteAlarmLogRepository logRepository, {
    String labelFallback = 'Alarm',
  }) async {
    final event = await consumeBackgroundEmergencyStop();
    if (event == null) return null;

    final db = await logRepository.database.open();
    final existing = await db.query(
      DbTables.alarms,
      columns: ['id', 'label'],
      where: 'id = ?',
      whereArgs: [event.alarmId],
      limit: 1,
    );
    final resolvedAlarmId = existing.isNotEmpty ? event.alarmId : null;
    final resolvedLabel = existing.isNotEmpty &&
            (existing.first['label'] as String? ?? '').trim().isNotEmpty
        ? (existing.first['label'] as String).trim()
        : labelFallback;

    return logRepository.insertLog(
      AlarmLog(
        alarmId: resolvedAlarmId,
        alarmLabelSnapshot: resolvedLabel,
        scheduledAt: event.stoppedAt,
        firedAt: event.stoppedAt,
        dismissedAt: event.stoppedAt,
        emergencyStopped: true,
        finalStatus: AlarmLogStatus.emergencyStopped,
        createdAt: event.stoppedAt,
      ),
    );
  }
}
