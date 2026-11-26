import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/repositories/quick_alarm_repository.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/alarm_scheduler_port.dart';
import 'package:wakequest/core/services/alarm_service.dart';
import 'package:wakequest/core/services/next_alarm_calculator.dart';

/// Unified execution payload used by the alarm ringing pipeline for both
/// regular alarms and quick alarms.
class AlarmRingExecutionPayload {
  const AlarmRingExecutionPayload({
    required this.alarmId,
    required this.label,
    required this.isQuickAlarm,
    required this.soundSource,
    required this.soundUri,
    required this.vibrationPattern,
    required this.gentleWakeEnabled,
    required this.volumeStart,
    required this.volumeMax,
    required this.snoozeDurationMin,
    required this.snoozeMax,
    required this.challenges,
    this.emergencyStopAllowed = true,
  });

  final int alarmId;
  final String label;
  final bool isQuickAlarm;
  final String soundSource;
  final String soundUri;
  final String vibrationPattern;
  final bool gentleWakeEnabled;
  final int volumeStart;
  final int volumeMax;
  final int snoozeDurationMin;
  final int snoozeMax;
  final List<AlarmChallengeConfig> challenges;

  /// Emergency stop must always remain accessible without completing challenges.
  final bool emergencyStopAllowed;
}

class QuickAlarmDismissOutcome {
  const QuickAlarmDismissOutcome({
    required this.alarmLogId,
    required this.updatedAlarm,
    required this.stoppedActiveRinging,
    this.nextActiveAlarm,
  });

  final int alarmLogId;
  final Alarm updatedAlarm;
  final bool stoppedActiveRinging;
  final NextActiveAlarmResult? nextActiveAlarm;
}

/// Bridges Quick Alarm into the exact same persistence, ringing, logging,
/// scheduling, and editing flow used by regular WakeQuest alarms.
class QuickAlarmIntegrationService {
  const QuickAlarmIntegrationService({
    required this.alarmRepository,
    required this.quickAlarmRepository,
    required this.alarmService,
    required this.scheduler,
  });

  final SqliteAlarmRepository alarmRepository;
  final QuickAlarmRepository quickAlarmRepository;
  final AlarmService alarmService;
  final AlarmSchedulerPort scheduler;

  /// Builds the shared ringing payload so quick alarms use the exact same
  /// audio, vibration, snooze, challenge, and emergency-stop pipeline.
  AlarmRingExecutionPayload buildRingPayload(Alarm alarm) {
    final orderedChallenges = List<AlarmChallengeConfig>.from(alarm.challenges)
      ..sort((a, b) => a.sequenceOrder.compareTo(b.sequenceOrder));

    return AlarmRingExecutionPayload(
      alarmId: alarm.id,
      label: alarm.displayLabel,
      isQuickAlarm: alarm.quickAlarm,
      soundSource: alarm.soundSource,
      soundUri: alarm.soundUri ?? 'sunrise_chime',
      vibrationPattern: alarm.vibrationPattern,
      gentleWakeEnabled: alarm.gentleWakeEnabled,
      volumeStart: alarm.volumeStart,
      volumeMax: alarm.volumeMax,
      snoozeDurationMin: alarm.snoozeDurationMin,
      snoozeMax: alarm.snoozeMax,
      challenges: List<AlarmChallengeConfig>.unmodifiable(orderedChallenges),
      emergencyStopAllowed: true,
    );
  }

  /// Queries the unified next active alarm across both regular and quick alarms.
  Future<NextActiveAlarmResult?> queryUnifiedNextActiveAlarm([
    DateTime? reference,
  ]) {
    return alarmRepository.queryNextActiveAlarm(reference);
  }

  /// Handles completion/dismissal of a firing quick alarm through the shared
  /// alarm lifecycle: logs into `alarm_logs`, auto-disables the one-shot quick
  /// alarm, stops active ringing, cancels native schedule, and returns the
  /// next active alarm (regular or quick).
  Future<QuickAlarmDismissOutcome?> handleQuickAlarmDismissed(
    int alarmId, {
    required DateTime scheduledAt,
    DateTime? firedAt,
    DateTime? dismissedAt,
    int snoozeCount = 0,
    bool challengeCompleted = false,
    int challengeAttempts = 0,
    bool emergencyStopped = false,
  }) async {
    final existing = await quickAlarmRepository.fetchQuickAlarmById(alarmId);
    if (existing == null) return null;

    final resolvedDismissedAt = dismissedAt ?? DateTime.now();
    final resolvedFiredAt = firedAt ?? scheduledAt;
    final finalStatus = emergencyStopped ? 'EMERGENCY_STOPPED' : 'DISMISSED';

    final db = await alarmRepository.database.open();
    final logId = await db.insert(DbTables.alarmLogs, <String, Object?>{
      'alarm_id': alarmId,
      'scheduled_at': scheduledAt.toIso8601String(),
      'fired_at': resolvedFiredAt.toIso8601String(),
      'dismissed_at': resolvedDismissedAt.toIso8601String(),
      'snooze_count': snoozeCount,
      'challenge_completed': challengeCompleted ? 1 : 0,
      'challenge_attempts': challengeAttempts,
      'wakeup_check_passed': 0,
      'emergency_stopped': emergencyStopped ? 1 : 0,
      'final_status': finalStatus,
      'created_at': resolvedDismissedAt.toIso8601String(),
    });

    final stopped = await scheduler.stopActiveAlarm(
      alarmId,
      emergency: emergencyStopped,
    );
    final updated = await alarmRepository.toggleAlarmAsync(alarmId, false);
    final nextActive = await alarmRepository.queryNextActiveAlarm(
      resolvedDismissedAt,
    );

    return QuickAlarmDismissOutcome(
      alarmLogId: logId,
      updatedAlarm: updated ?? existing.copyWith(enabled: false),
      stoppedActiveRinging: stopped,
      nextActiveAlarm: nextActive,
    );
  }

  /// Promotes an existing quick alarm into a regular alarm so the user can
  /// attach repeating days, gentle wake, or additional challenges via `AlarmService`.
  Future<SaveAlarmOutcome?> promoteQuickAlarmToRegular(
    int alarmId, {
    String? label,
    List<int>? daysOfWeek,
    bool? repeatEnabled,
  }) async {
    final existing = await quickAlarmRepository.fetchQuickAlarmById(alarmId);
    if (existing == null) return null;

    final promoted = existing.copyWith(
      quickAlarm: false,
      label: label ?? existing.label,
      daysOfWeek: daysOfWeek ?? existing.daysOfWeek,
      repeatEnabled: repeatEnabled ??
          ((daysOfWeek ?? existing.daysOfWeek).isNotEmpty),
      enabled: true,
    );
    return alarmService.saveAlarm(promoted);
  }
}
