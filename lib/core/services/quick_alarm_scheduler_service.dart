import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/quick_alarm_request.dart';
import 'package:wakequest/core/repositories/quick_alarm_repository.dart';
import 'package:wakequest/core/services/alarm_scheduler_port.dart';
import 'package:wakequest/core/services/quick_alarm_validation_service.dart';

class QuickAlarmScheduleOutcome {
  const QuickAlarmScheduleOutcome({
    required this.record,
    required this.scheduleResult,
    this.fallbackAdvisory,
  });

  final QuickAlarmRecord record;
  final ScheduleResult scheduleResult;
  final String? fallbackAdvisory;
}

class QuickAlarmCancelOutcome {
  const QuickAlarmCancelOutcome({
    required this.cancelled,
    this.cancelledAlarm,
    this.stoppedActiveRinging = false,
    this.reason,
  });

  final bool cancelled;
  final Alarm? cancelledAlarm;
  final bool stoppedActiveRinging;
  final String? reason;
}

class QuickAlarmCancelAllOutcome {
  const QuickAlarmCancelAllOutcome({
    required this.cancelledCount,
    required this.cancelledAlarms,
  });

  final int cancelledCount;
  final List<Alarm> cancelledAlarms;
}

class QuickAlarmSchedulerService {
  const QuickAlarmSchedulerService({
    required this.repository,
    required this.scheduler,
    this.validator = const QuickAlarmValidationService(),
  });

  final QuickAlarmRepository repository;
  final AlarmSchedulerPort scheduler;
  final QuickAlarmValidationService validator;

  /// Validates, persists, and schedules a Quick Alarm at exact `now + durationMinutes`.
  Future<QuickAlarmScheduleOutcome> scheduleQuickAlarm(
    QuickAlarmDraft draft, {
    DateTime? reference,
  }) async {
    final now = reference ?? DateTime.now();
    final validation = validator.validateDraft(draft, reference: now);
    if (!validation.isValid) {
      throw QuickAlarmValidationException(validation.errors);
    }

    final exactTarget = now.add(Duration(minutes: draft.durationMinutes));
    final record = await repository.createQuickAlarm(draft, reference: now);
    final scheduleResult = await scheduler.scheduleAt(record.alarm, exactTarget);

    final advisory = (!scheduleResult.exact && scheduleResult.scheduled)
        ? 'Izin Exact Alarm tidak aktif; alarm cepat memakai fallback perkiraan waktu Android.'
        : null;

    return QuickAlarmScheduleOutcome(
      record: QuickAlarmRecord(alarm: record.alarm, targetTime: exactTarget),
      scheduleResult: scheduleResult,
      fallbackAdvisory: advisory,
    );
  }

  /// Cancels a scheduled quick alarm, stops active ringing if any, and removes it from SQLite.
  Future<bool> cancelQuickAlarm(int alarmId) async {
    final outcome = await cancelQuickAlarmDetailed(alarmId);
    return outcome.cancelled;
  }

  /// Detailed cancellation with guard against regular alarms, active-ringing stop,
  /// and snapshot preservation for undo flows.
  Future<QuickAlarmCancelOutcome> cancelQuickAlarmDetailed(
    int alarmId, {
    bool stopIfRinging = true,
  }) async {
    final existing = await repository.alarmRepository.fetchAlarmById(alarmId);
    if (existing == null) {
      return const QuickAlarmCancelOutcome(
        cancelled: false,
        reason: 'NOT_FOUND',
      );
    }
    if (!existing.quickAlarm) {
      return const QuickAlarmCancelOutcome(
        cancelled: false,
        reason: 'NOT_A_QUICK_ALARM',
      );
    }

    await scheduler.cancelAlarm(alarmId);
    var stoppedRinging = false;
    if (stopIfRinging) {
      stoppedRinging = await scheduler.stopActiveAlarm(alarmId);
    }

    final deleted = await repository.cancelQuickAlarm(alarmId);
    return QuickAlarmCancelOutcome(
      cancelled: deleted,
      cancelledAlarm: deleted ? existing : null,
      stoppedActiveRinging: stoppedRinging,
      reason: deleted ? null : 'DELETE_FAILED',
    );
  }

  /// Cancels every persisted quick alarm while leaving regular alarms untouched.
  Future<QuickAlarmCancelAllOutcome> cancelAllQuickAlarms({
    bool stopIfRinging = true,
  }) async {
    final quickAlarms = await repository.fetchAllQuickAlarms();
    final cancelled = <Alarm>[];
    for (final alarm in quickAlarms) {
      final outcome = await cancelQuickAlarmDetailed(
        alarm.id,
        stopIfRinging: stopIfRinging,
      );
      if (outcome.cancelled && outcome.cancelledAlarm != null) {
        cancelled.add(outcome.cancelledAlarm!);
      }
    }
    return QuickAlarmCancelAllOutcome(
      cancelledCount: cancelled.length,
      cancelledAlarms: List<Alarm>.unmodifiable(cancelled),
    );
  }

  /// Restores a previously cancelled quick alarm if its target time is still in the future.
  Future<QuickAlarmScheduleOutcome?> restoreCancelledQuickAlarm(
    QuickAlarmRecord record, {
    DateTime? reference,
  }) async {
    final now = reference ?? DateTime.now();
    if (!record.alarm.quickAlarm || record.isExpired(now)) {
      return null;
    }

    await repository.restoreQuickAlarm(record.alarm);
    final scheduleResult = await scheduler.scheduleAt(
      record.alarm,
      record.targetTime,
    );
    final advisory = (!scheduleResult.exact && scheduleResult.scheduled)
        ? 'Izin Exact Alarm tidak aktif; alarm cepat memakai fallback perkiraan waktu Android.'
        : null;

    return QuickAlarmScheduleOutcome(
      record: record,
      scheduleResult: scheduleResult,
      fallbackAdvisory: advisory,
    );
  }
}
