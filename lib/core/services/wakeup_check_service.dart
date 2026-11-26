import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_log.dart';
import 'package:wakequest/core/repositories/alarm_log_repository.dart';
import 'package:wakequest/core/services/alarm_scheduler_port.dart';

class WakeUpCheckScheduleResult {
  const WakeUpCheckScheduleResult({
    required this.scheduled,
    required this.requestId,
    this.scheduledFor,
    this.scheduleResult,
    this.log,
    this.reason,
  });

  final bool scheduled;
  final int requestId;
  final DateTime? scheduledFor;
  final ScheduleResult? scheduleResult;
  final AlarmLog? log;
  final String? reason;
}

class WakeUpCheckOutcomeResult {
  const WakeUpCheckOutcomeResult({
    required this.confirmedAwake,
    required this.reRingTriggered,
    this.reRingAt,
    this.log,
  });

  final bool confirmedAwake;
  final bool reRingTriggered;
  final DateTime? reRingAt;
  final AlarmLog? log;
}

/// Schedules post-dismiss Wake-up Checks, records user confirmation in SQLite
/// `alarm_logs`, and triggers an automatic re-ring if the user fails to confirm.
class WakeUpCheckService {
  WakeUpCheckService({
    required this.scheduler,
    required this.logRepository,
    DateTime Function()? nowProvider,
  }) : _nowProvider = nowProvider ?? DateTime.now;

  static const int requestIdOffset = 500000;

  final AlarmSchedulerPort scheduler;
  final SqliteAlarmLogRepository logRepository;
  final DateTime Function() _nowProvider;

  static int requestIdForAlarm(int alarmId) => requestIdOffset + alarmId;

  Future<WakeUpCheckScheduleResult> scheduleWakeUpCheck({
    required Alarm alarm,
    int? logId,
    DateTime? dismissedAt,
  }) async {
    final requestId = requestIdForAlarm(alarm.id);
    if (alarm.wakeupCheckDelayMin <= 0) {
      return WakeUpCheckScheduleResult(
        scheduled: false,
        requestId: requestId,
        reason: 'WAKEUP_CHECK_DISABLED',
      );
    }

    final now = dismissedAt ?? _nowProvider();
    final delayMin = alarm.wakeupCheckDelayMin.clamp(1, 30);
    final scheduledFor = now.add(Duration(minutes: delayMin));

    final checkPayload = alarm.copyWith(
      id: requestId,
      label: 'Wake-up Check · ${alarm.displayLabel}',
      enabled: true,
      repeatEnabled: false,
      quickAlarm: true,
    );

    final scheduleResult = await scheduler.scheduleAt(checkPayload, scheduledFor);
    final log = await _attachScheduleToLog(
      alarm: alarm,
      logId: logId,
      scheduledFor: scheduledFor,
      now: now,
    );

    return WakeUpCheckScheduleResult(
      scheduled: scheduleResult.scheduled,
      requestId: requestId,
      scheduledFor: scheduledFor,
      scheduleResult: scheduleResult,
      log: log,
      reason: scheduleResult.fallbackReason,
    );
  }

  /// Marks Wake-up Check as passed, cancels any pending check alarm, and updates SQLite.
  Future<WakeUpCheckOutcomeResult> confirmAwake({
    required int alarmId,
    required int logId,
  }) async {
    final now = _nowProvider();
    await scheduler.cancelAlarm(requestIdForAlarm(alarmId));

    final existing = await logRepository.fetchById(logId);
    AlarmLog? updated;
    if (existing != null) {
      updated = await logRepository.updateLog(
        existing.copyWith(
          wakeUpCheckPassed: true,
          wakeUpCheckConfirmedAt: now,
          finalStatus: AlarmLogStatus.dismissed,
        ),
      );
    }

    return WakeUpCheckOutcomeResult(
      confirmedAwake: true,
      reRingTriggered: false,
      log: updated,
    );
  }

  /// Called when the Wake-up Check window expires without confirmation:
  /// logs `WAKEUP_CHECK_FAILED` and schedules an immediate re-ring.
  Future<WakeUpCheckOutcomeResult> handleTimeoutReRing({
    required Alarm alarm,
    required int logId,
    Duration reRingDelay = const Duration(seconds: 5),
  }) async {
    final now = _nowProvider();
    final reRingAt = now.add(reRingDelay);

    final existing = await logRepository.fetchById(logId);
    AlarmLog? updated;
    if (existing != null) {
      updated = await logRepository.updateLog(
        existing.copyWith(
          wakeUpCheckPassed: false,
          finalStatus: AlarmLogStatus.wakeUpCheckFailed,
        ),
      );
    }

    final reRingPayload = alarm.copyWith(
      id: requestIdForAlarm(alarm.id),
      label: 'Bangun Lagi! · ${alarm.displayLabel}',
      enabled: true,
      repeatEnabled: false,
      quickAlarm: true,
    );
    final scheduleResult = await scheduler.scheduleAt(reRingPayload, reRingAt);

    return WakeUpCheckOutcomeResult(
      confirmedAwake: false,
      reRingTriggered: scheduleResult.scheduled,
      reRingAt: reRingAt,
      log: updated,
    );
  }

  Future<void> cancelPendingWakeUpCheck(int alarmId) async {
    await scheduler.cancelAlarm(requestIdForAlarm(alarmId));
  }

  Future<AlarmLog> _attachScheduleToLog({
    required Alarm alarm,
    required int? logId,
    required DateTime scheduledFor,
    required DateTime now,
  }) async {
    if (logId != null && logId > 0) {
      final existing = await logRepository.fetchById(logId);
      if (existing != null) {
        return logRepository.updateLog(
          existing.copyWith(wakeUpCheckScheduledAt: scheduledFor),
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
        wakeUpCheckScheduledAt: scheduledFor,
        finalStatus: AlarmLogStatus.dismissed,
        createdAt: now,
      ),
    );
  }
}
