import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/quick_alarm_request.dart';
import 'package:wakequest/core/repositories/quick_alarm_repository.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/alarm_scheduler_port.dart';

class QuickAlarmRecoveryOutcome {
  const QuickAlarmRecoveryOutcome({
    required this.restoredRecords,
    required this.expiredAlarms,
    required this.exactCount,
    required this.fallbackCount,
  });

  final List<QuickAlarmRecord> restoredRecords;
  final List<Alarm> expiredAlarms;
  final int exactCount;
  final int fallbackCount;

  int get totalProcessed => restoredRecords.length + expiredAlarms.length;
}

/// Restores active Quick Alarms after app restart or device reboot, preserving
/// exact target timestamps for upcoming timers and cleanly expiring quick alarms
/// whose target time passed while the device was powered off.
class QuickAlarmRecoveryService {
  const QuickAlarmRecoveryService({
    required this.alarmRepository,
    required this.quickAlarmRepository,
    required this.scheduler,
  });

  final SqliteAlarmRepository alarmRepository;
  final QuickAlarmRepository quickAlarmRepository;
  final AlarmSchedulerPort scheduler;

  /// Resolves the authoritative target timestamp for a persisted quick alarm.
  static DateTime resolveTargetTime(Alarm alarm) {
    if (alarm.quickTargetAt != null) {
      return alarm.quickTargetAt!;
    }
    final created = alarm.createdAt;
    final sameDay = DateTime(
      created.year,
      created.month,
      created.day,
      alarm.hour,
      alarm.minute,
    );
    return sameDay.isAfter(created)
        ? sameDay
        : sameDay.add(const Duration(days: 1));
  }

  Future<QuickAlarmRecoveryOutcome> recoverAfterRestart({
    DateTime? reference,
  }) async {
    final now = reference ?? DateTime.now();
    final activeQuickAlarms = await quickAlarmRepository.fetchActiveQuickAlarms();

    final restored = <QuickAlarmRecord>[];
    final expired = <Alarm>[];
    var exactCount = 0;
    var fallbackCount = 0;

    for (final alarm in activeQuickAlarms) {
      final targetTime = resolveTargetTime(alarm);

      if (targetTime.isAfter(now)) {
        final result = await scheduler.scheduleAt(alarm, targetTime);
        if (result.scheduled) {
          restored.add(QuickAlarmRecord(alarm: alarm, targetTime: targetTime));
          if (result.exact) {
            exactCount++;
          } else {
            fallbackCount++;
          }
        }
      } else {
        await scheduler.cancelAlarm(alarm.id);
        final disabled = await alarmRepository.toggleAlarmAsync(alarm.id, false);
        await _recordExpiredOfflineLog(
          alarmId: alarm.id,
          scheduledAt: targetTime,
          detectedAt: now,
        );
        expired.add(disabled ?? alarm.copyWith(enabled: false));
      }
    }

    return QuickAlarmRecoveryOutcome(
      restoredRecords: List<QuickAlarmRecord>.unmodifiable(restored),
      expiredAlarms: List<Alarm>.unmodifiable(expired),
      exactCount: exactCount,
      fallbackCount: fallbackCount,
    );
  }

  Future<void> _recordExpiredOfflineLog({
    required int alarmId,
    required DateTime scheduledAt,
    required DateTime detectedAt,
  }) async {
    final db = await alarmRepository.database.open();
    final scheduledIso = scheduledAt.toIso8601String();
    final existing = await db.query(
      DbTables.alarmLogs,
      columns: ['id'],
      where: 'alarm_id = ? AND scheduled_at = ? AND final_status = ?',
      whereArgs: [alarmId, scheduledIso, 'EXPIRED_OFFLINE'],
      limit: 1,
    );
    if (existing.isNotEmpty) return;

    await db.insert(DbTables.alarmLogs, <String, Object?>{
      'alarm_id': alarmId,
      'scheduled_at': scheduledIso,
      'fired_at': null,
      'dismissed_at': null,
      'snooze_count': 0,
      'challenge_completed': 0,
      'challenge_attempts': 0,
      'wakeup_check_passed': 0,
      'emergency_stopped': 0,
      'final_status': 'EXPIRED_OFFLINE',
      'created_at': detectedAt.toIso8601String(),
    });
  }
}
