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

  Future<bool> cancelQuickAlarm(int alarmId) async {
    final deleted = await repository.cancelQuickAlarm(alarmId);
    await scheduler.cancelAlarm(alarmId);
    return deleted;
  }
}
