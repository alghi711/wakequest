import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_log.dart';
import 'package:wakequest/core/repositories/alarm_challenge_repository.dart';
import 'package:wakequest/core/repositories/alarm_log_repository.dart';
import 'package:wakequest/core/services/alarm_overlay_safety_service.dart';
import 'package:wakequest/core/services/alarm_scheduler_port.dart';
import 'package:wakequest/core/services/alarm_vibration_service.dart';
import 'package:wakequest/core/services/challenges/challenge_validation_service.dart';
import 'package:wakequest/core/services/emergency_stop_service.dart';
import 'package:wakequest/core/services/wakeup_check_service.dart';
import 'package:wakequest/features/challenges/models/challenge_run_state.dart';

class AlarmDismissalResult {
  const AlarmDismissalResult({
    required this.dismissed,
    required this.emergencyStopped,
    required this.rescheduledNextOccurrence,
    this.log,
    this.wakeUpCheck,
    this.reason,
  });

  final bool dismissed;
  final bool emergencyStopped;
  final bool rescheduledNextOccurrence;
  final AlarmLog? log;
  final WakeUpCheckScheduleResult? wakeUpCheck;
  final String? reason;
}

/// Integrates wake-up challenge completion with native alarm dismissal,
/// vibration cleanup, lock-screen window release, next-occurrence rescheduling,
/// Wake-up Check scheduling, and unconditional Emergency Stop fallback.
class AlarmDismissalCoordinator {
  AlarmDismissalCoordinator({
    required this.scheduler,
    required this.logRepository,
    required this.challengeRepository,
    ChallengeValidationService? validationService,
    EmergencyStopService? emergencyStopService,
    WakeUpCheckService? wakeUpCheckService,
    AlarmVibrationService? vibrationService,
    AlarmOverlaySafetyService? overlaySafetyService,
    DateTime Function()? nowProvider,
  })  : _validationService = validationService ??
            ChallengeValidationService(
              challengeRepository: challengeRepository,
              logRepository: logRepository,
              nowProvider: nowProvider,
            ),
        _emergencyStopService = emergencyStopService ??
            EmergencyStopService(
              scheduler: scheduler,
              logRepository: logRepository,
              vibrationService: vibrationService,
              wakeUpCheckService: wakeUpCheckService,
              nowProvider: nowProvider,
            ),
        _wakeUpCheckService = wakeUpCheckService ??
            WakeUpCheckService(
              scheduler: scheduler,
              logRepository: logRepository,
              nowProvider: nowProvider,
            ),
        _vibrationService = vibrationService ?? const AlarmVibrationService(),
        _overlaySafetyService =
            overlaySafetyService ?? const AlarmOverlaySafetyService(),
        _nowProvider = nowProvider ?? DateTime.now;

  final AlarmSchedulerPort scheduler;
  final SqliteAlarmLogRepository logRepository;
  final SqliteAlarmChallengeRepository challengeRepository;
  final ChallengeValidationService _validationService;
  final EmergencyStopService _emergencyStopService;
  final WakeUpCheckService _wakeUpCheckService;
  final AlarmVibrationService _vibrationService;
  final AlarmOverlaySafetyService _overlaySafetyService;
  final DateTime Function() _nowProvider;

  /// Creates the initial `RINGING` row in `alarm_logs` when an alarm triggers.
  Future<AlarmLog> beginRingingSession(Alarm alarm) async {
    final now = _nowProvider();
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
        finalStatus: AlarmLogStatus.ringing,
        createdAt: now,
      ),
    );
  }

  /// Finalizes alarm dismissal once challenges complete (or immediately if
  /// Emergency Stop was triggered). Refuses non-emergency dismissal if required
  /// challenges remain incomplete.
  Future<AlarmDismissalResult> dismissAlarm({
    required Alarm alarm,
    required int alarmLogId,
    ChallengeRunResult? challengeResult,
    int snoozeCount = 0,
    int finalVolumePercent = 0,
  }) async {
    // 1. Emergency Stop always bypasses challenge requirements unconditionally.
    if (challengeResult?.emergencyStopped == true) {
      final emergency = await _emergencyStopService.triggerEmergencyStop(
        alarm: alarm,
        activeLogId: alarmLogId,
        snoozeCount: snoozeCount,
        challengeAttempts: challengeResult!.totalAttempts,
        finalVolumePercent: finalVolumePercent,
      );
      await _overlaySafetyService.releaseAlarmWindowFlags();
      return AlarmDismissalResult(
        dismissed: true,
        emergencyStopped: true,
        rescheduledNextOccurrence: false,
        log: emergency.log,
      );
    }

    // 2. Enforce challenge completion gate when required challenges exist.
    final requiredChallenges =
        alarm.challenges.where((c) => c.isRequired).toList(growable: false);
    if (requiredChallenges.isNotEmpty) {
      final passedAll = challengeResult != null &&
          challengeResult.allCompleted &&
          challengeResult.completedCount >= requiredChallenges.length;
      if (!passedAll) {
        return const AlarmDismissalResult(
          dismissed: false,
          emergencyStopped: false,
          rescheduledNextOccurrence: false,
          reason: 'CHALLENGES_INCOMPLETE',
        );
      }
    }

    // 3. Silence native foreground service, vibration, and release lock-screen flags.
    await scheduler.stopActiveAlarm(alarm.id, emergency: false);
    await _vibrationService.stopVibration();
    await _overlaySafetyService.releaseAlarmWindowFlags();

    // 4. Persist completed state into SQLite `alarm_logs`.
    AlarmLog? updatedLog = await _validationService.markAllChallengesCompleted(
      alarmLogId: alarmLogId,
      finalVolumePercent: finalVolumePercent,
    );
    if (updatedLog != null && challengeResult != null) {
      updatedLog = await logRepository.updateLog(
        updatedLog.copyWith(
          snoozeCount: snoozeCount > updatedLog.snoozeCount
              ? snoozeCount
              : updatedLog.snoozeCount,
          challengeAttempts:
              challengeResult.totalAttempts > updatedLog.challengeAttempts
                  ? challengeResult.totalAttempts
                  : updatedLog.challengeAttempts,
          challengeCompleted: alarm.challenges.isEmpty
              ? false
              : challengeResult.allCompleted,
        ),
      );
    }

    // 5. Reschedule next recurring occurrence or cancel one-shot/quick slot.
    var rescheduled = false;
    if (alarm.repeatEnabled && alarm.enabled && !alarm.quickAlarm) {
      final nextSched = await scheduler.scheduleAlarm(alarm);
      rescheduled = nextSched.scheduled;
    } else {
      await scheduler.cancelAlarm(alarm.id);
    }

    // 6. Schedule post-dismiss Wake-up Check if configured on the alarm.
    WakeUpCheckScheduleResult? wakeUpCheck;
    if (alarm.wakeupCheckDelayMin > 0) {
      wakeUpCheck = await _wakeUpCheckService.scheduleWakeUpCheck(
        alarm: alarm,
        logId: alarmLogId,
        dismissedAt: _nowProvider(),
      );
      updatedLog = wakeUpCheck.log ?? updatedLog;
    }

    return AlarmDismissalResult(
      dismissed: true,
      emergencyStopped: false,
      rescheduledNextOccurrence: rescheduled,
      log: updatedLog,
      wakeUpCheck: wakeUpCheck,
    );
  }
}
