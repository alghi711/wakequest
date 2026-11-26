import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_log.dart';
import 'package:wakequest/core/repositories/alarm_log_repository.dart';
import 'package:wakequest/core/services/alarm_scheduler_port.dart';
import 'package:wakequest/core/services/alarm_vibration_service.dart';

class SmartSnoozeResult {
  const SmartSnoozeResult({
    required this.allowed,
    required this.snoozeUsed,
    required this.snoozeMax,
    required this.remainingSnoozes,
    this.snoozeUntil,
    this.scheduleResult,
    this.log,
    this.reason,
  });

  final bool allowed;
  final int snoozeUsed;
  final int snoozeMax;
  final int remainingSnoozes;
  final DateTime? snoozeUntil;
  final ScheduleResult? scheduleResult;
  final AlarmLog? log;
  final String? reason;
}

/// Enforces per-alarm Smart Snooze quota, stops current alarm ringing/vibration,
/// schedules the snooze re-trigger, and persists snooze counts in SQLite `alarm_logs`.
class SmartSnoozeService {
  SmartSnoozeService({
    required this.scheduler,
    required this.logRepository,
    AlarmVibrationService? vibrationService,
    DateTime Function()? nowProvider,
  })  : _vibrationService = vibrationService ?? const AlarmVibrationService(),
        _nowProvider = nowProvider ?? DateTime.now;

  final AlarmSchedulerPort scheduler;
  final SqliteAlarmLogRepository logRepository;
  final AlarmVibrationService _vibrationService;
  final DateTime Function() _nowProvider;

  bool canSnooze(Alarm alarm, int currentSnoozeCount) {
    return alarm.snoozeMax > 0 && currentSnoozeCount < alarm.snoozeMax;
  }

  Future<SmartSnoozeResult> snoozeAlarm({
    required Alarm alarm,
    required int currentSnoozeCount,
    int? activeLogId,
    int currentVolumePercent = 0,
  }) async {
    final maxSnooze = alarm.snoozeMax.clamp(0, 10);
    if (maxSnooze <= 0) {
      return SmartSnoozeResult(
        allowed: false,
        snoozeUsed: currentSnoozeCount,
        snoozeMax: 0,
        remainingSnoozes: 0,
        reason: 'SNOOZE_DISABLED',
      );
    }

    if (currentSnoozeCount >= maxSnooze) {
      return SmartSnoozeResult(
        allowed: false,
        snoozeUsed: currentSnoozeCount,
        snoozeMax: maxSnooze,
        remainingSnoozes: 0,
        reason: 'SNOOZE_LIMIT_REACHED',
      );
    }

    final now = _nowProvider();
    final durationMin = alarm.snoozeDurationMin.clamp(1, 60);
    final snoozeUntil = now.add(Duration(minutes: durationMin));
    final nextCount = currentSnoozeCount + 1;

    await scheduler.stopActiveAlarm(alarm.id, emergency: false);
    await _vibrationService.stopVibration();

    final scheduleResult = await scheduler.scheduleAt(
      alarm.copyWith(enabled: true),
      snoozeUntil,
    );

    final persistedLog = await _upsertSnoozeLog(
      alarm: alarm,
      activeLogId: activeLogId,
      snoozeCount: nextCount,
      currentVolumePercent: currentVolumePercent,
      now: now,
    );

    return SmartSnoozeResult(
      allowed: true,
      snoozeUsed: nextCount,
      snoozeMax: maxSnooze,
      remainingSnoozes: (maxSnooze - nextCount).clamp(0, maxSnooze),
      snoozeUntil: snoozeUntil,
      scheduleResult: scheduleResult,
      log: persistedLog,
    );
  }

  Future<AlarmLog> _upsertSnoozeLog({
    required Alarm alarm,
    required int? activeLogId,
    required int snoozeCount,
    required int currentVolumePercent,
    required DateTime now,
  }) async {
    if (activeLogId != null && activeLogId > 0) {
      final existing = await logRepository.fetchById(activeLogId);
      if (existing != null) {
        return logRepository.updateLog(
          existing.copyWith(
            snoozeCount: snoozeCount,
            finalVolumePercent: currentVolumePercent,
            finalStatus: AlarmLogStatus.snoozed,
          ),
        );
      }
    }

    final db = await logRepository.database.open();
    final parentRows = await db.query(
      DbTables.alarms,
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [alarm.id],
      limit: 1,
    );
    final fkAlarmId = parentRows.isNotEmpty ? alarm.id : null;

    return logRepository.insertLog(
      AlarmLog(
        alarmId: fkAlarmId,
        alarmLabelSnapshot: alarm.displayLabel,
        scheduledAt: now,
        firedAt: now,
        snoozeCount: snoozeCount,
        finalVolumePercent: currentVolumePercent,
        finalStatus: AlarmLogStatus.snoozed,
        createdAt: now,
      ),
    );
  }

  Future<int> totalSnoozesForAlarm(int alarmId) async {
    final logs = await logRepository.fetchByAlarmId(alarmId, limit: 100);
    var total = 0;
    for (final entry in logs) {
      total += entry.snoozeCount;
    }
    return total;
  }
}
