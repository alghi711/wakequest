import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_log.dart';
import 'package:wakequest/core/repositories/alarm_log_repository.dart';
import 'package:wakequest/core/services/alarm_scheduler_port.dart';
import 'package:wakequest/core/services/alarm_vibration_service.dart';
import 'package:wakequest/core/services/full_screen_notification_service.dart';
import 'package:wakequest/core/services/wakeup_check_service.dart';

class EmergencyStopResult {
  const EmergencyStopResult({
    required this.stopped,
    required this.stoppedAt,
    required this.log,
    required this.cancelledPendingWakeUpCheck,
    required this.cancelledOneShotSchedule,
  });

  final bool stopped;
  final DateTime stoppedAt;
  final AlarmLog log;
  final bool cancelledPendingWakeUpCheck;
  final bool cancelledOneShotSchedule;
}

/// Guarantees unconditional, zero-challenge Emergency Stop execution:
/// silences active alarm audio/service, stops vibration, cancels any pending
/// Wake-up Check, and persists an `EMERGENCY_STOPPED` audit record in SQLite.
class EmergencyStopService {
  EmergencyStopService({
    required this.scheduler,
    required this.logRepository,
    AlarmVibrationService? vibrationService,
    WakeUpCheckService? wakeUpCheckService,
    FullScreenNotificationService? fullScreenNotificationService,
    DateTime Function()? nowProvider,
  })  : _vibrationService = vibrationService ?? const AlarmVibrationService(),
        _wakeUpCheckService = wakeUpCheckService ??
            WakeUpCheckService(
              scheduler: scheduler,
              logRepository: logRepository,
              nowProvider: nowProvider,
            ),
        _fullScreenNotificationService = fullScreenNotificationService ??
            const FullScreenNotificationService(),
        _nowProvider = nowProvider ?? DateTime.now;

  final AlarmSchedulerPort scheduler;
  final SqliteAlarmLogRepository logRepository;
  final AlarmVibrationService _vibrationService;
  final WakeUpCheckService _wakeUpCheckService;
  final FullScreenNotificationService _fullScreenNotificationService;
  final DateTime Function() _nowProvider;

  /// Immediately stops [alarm] without requiring any challenge completion
  /// and writes an `EMERGENCY_STOPPED` entry to `alarm_logs`.
  Future<EmergencyStopResult> triggerEmergencyStop({
    required Alarm alarm,
    int? activeLogId,
    int snoozeCount = 0,
    int challengeAttempts = 0,
    int finalVolumePercent = 0,
  }) async {
    final now = _nowProvider();

    // Always silence native foreground service + vibration first.
    await scheduler.stopActiveAlarm(alarm.id, emergency: true);
    await _vibrationService.stopVibration();
    await _wakeUpCheckService.cancelPendingWakeUpCheck(alarm.id);

    final shouldCancelSlot = !alarm.repeatEnabled || alarm.quickAlarm;
    if (shouldCancelSlot) {
      await scheduler.cancelAlarm(alarm.id);
    }

    final log = await _persistEmergencyLog(
      alarm: alarm,
      activeLogId: activeLogId,
      snoozeCount: snoozeCount,
      challengeAttempts: challengeAttempts,
      finalVolumePercent: finalVolumePercent,
      now: now,
    );

    return EmergencyStopResult(
      stopped: true,
      stoppedAt: now,
      log: log,
      cancelledPendingWakeUpCheck: true,
      cancelledOneShotSchedule: shouldCancelSlot,
    );
  }

  /// Syncs any Emergency Stop triggered directly from Android's notification shade.
  Future<AlarmLog?> syncPendingNotificationEmergencyStop() {
    return _fullScreenNotificationService
        .reconcileBackgroundEmergencyStop(logRepository);
  }

  Future<List<AlarmLog>> fetchEmergencyStopHistory({int limit = 25}) {
    return logRepository.fetchRecent(
      limit: limit,
      status: AlarmLogStatus.emergencyStopped,
    );
  }

  Future<AlarmLog> _persistEmergencyLog({
    required Alarm alarm,
    required int? activeLogId,
    required int snoozeCount,
    required int challengeAttempts,
    required int finalVolumePercent,
    required DateTime now,
  }) async {
    if (activeLogId != null && activeLogId > 0) {
      final existing = await logRepository.fetchById(activeLogId);
      if (existing != null) {
        return logRepository.updateLog(
          existing.copyWith(
            dismissedAt: now,
            snoozeCount: snoozeCount > existing.snoozeCount
                ? snoozeCount
                : existing.snoozeCount,
            challengeCompleted: false,
            challengeAttempts: challengeAttempts > existing.challengeAttempts
                ? challengeAttempts
                : existing.challengeAttempts,
            wakeUpCheckPassed: false,
            emergencyStopped: true,
            finalVolumePercent: finalVolumePercent,
            finalStatus: AlarmLogStatus.emergencyStopped,
          ),
        );
      }
    }

    final db = await logRepository.database.open();
    final rows = await db.query(
      DbTables.alarms,
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [alarm.id],
      limit: 1,
    );
    final fkAlarmId = rows.isNotEmpty ? alarm.id : null;

    return logRepository.insertLog(
      AlarmLog(
        alarmId: fkAlarmId,
        alarmLabelSnapshot: alarm.displayLabel,
        scheduledAt: now,
        firedAt: now,
        dismissedAt: now,
        snoozeCount: snoozeCount,
        challengeCompleted: false,
        challengeAttempts: challengeAttempts,
        wakeUpCheckPassed: false,
        emergencyStopped: true,
        finalVolumePercent: finalVolumePercent,
        finalStatus: AlarmLogStatus.emergencyStopped,
        createdAt: now,
      ),
    );
  }
}
