import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/models/alarm_log.dart';
import 'package:wakequest/core/models/routine_models.dart';
import 'package:wakequest/core/repositories/alarm_log_repository.dart';
import 'package:wakequest/features/ringing/presentation/alarm_ring_page.dart';
import 'package:wakequest/features/ringing/presentation/widgets/alarm_completion_summary_sheet.dart';

/// Records every end-to-end outcome emitted by [AlarmRingFlowPage] (snooze,
/// challenge completion, direct dismiss, or Emergency Stop) into SQLite
/// `alarm_logs` so daily/weekly statistics stay 100% accurate offline.
class AlarmFlowTelemetryRecorder {
  AlarmFlowTelemetryRecorder({
    required this.logRepository,
    DateTime Function()? nowProvider,
  }) : _nowProvider = nowProvider ?? DateTime.now;

  final SqliteAlarmLogRepository logRepository;
  final DateTime Function() _nowProvider;

  Future<AlarmLog> recordFlowSummary({
    int? alarmId,
    required AlarmCompletionSummary summary,
    int? activeLogId,
    int finalVolumePercent = 0,
    bool wakeUpCheckPassed = false,
  }) async {
    final ts = summary.dismissedAt;
    final status = switch (summary.action) {
      AlarmRingAction.snoozed => AlarmLogStatus.snoozed,
      AlarmRingAction.emergencyStopped => AlarmLogStatus.emergencyStopped,
      AlarmRingAction.startChallenge ||
      AlarmRingAction.dismissDirect =>
        AlarmLogStatus.dismissed,
    };
    final isEmergency = summary.action == AlarmRingAction.emergencyStopped;
    final challengePassed = !isEmergency &&
        summary.totalChallenges > 0 &&
        summary.challengesCompleted >= summary.totalChallenges;

    if (activeLogId != null && activeLogId > 0) {
      final existing = await logRepository.fetchById(activeLogId);
      if (existing != null) {
        return logRepository.updateLog(
          existing.copyWith(
            alarmLabelSnapshot: summary.alarmLabel,
            dismissedAt: status == AlarmLogStatus.snoozed ? null : ts,
            snoozeCount: summary.snoozeCount > existing.snoozeCount
                ? summary.snoozeCount
                : existing.snoozeCount,
            challengeCompleted: challengePassed,
            challengeAttempts: summary.challengeAttempts > existing.challengeAttempts
                ? summary.challengeAttempts
                : existing.challengeAttempts,
            challengesTotal: summary.totalChallenges,
            challengesCompletedCount: summary.challengesCompleted,
            wakeUpCheckPassed: wakeUpCheckPassed || existing.wakeUpCheckPassed,
            emergencyStopped: isEmergency,
            finalVolumePercent: finalVolumePercent > 0
                ? finalVolumePercent
                : existing.finalVolumePercent,
            finalStatus: status,
            localDate: RoutineDailyLogRecord.formatDateKey(ts),
            wakeHour: ts.hour,
            wakeMinute: ts.minute,
          ),
        );
      }
    }

    int? safeAlarmId;
    if (alarmId != null && alarmId > 0) {
      final db = await logRepository.database.open();
      final rows = await db.query(
        DbTables.alarms,
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [alarmId],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        safeAlarmId = alarmId;
      }
    }

    return logRepository.insertLog(
      AlarmLog(
        alarmId: safeAlarmId,
        alarmLabelSnapshot: summary.alarmLabel,
        scheduledAt: ts,
        firedAt: ts,
        dismissedAt: status == AlarmLogStatus.snoozed ? null : ts,
        snoozeCount: summary.snoozeCount,
        challengeCompleted: challengePassed,
        challengeAttempts: summary.challengeAttempts,
        challengesTotal: summary.totalChallenges,
        challengesCompletedCount: summary.challengesCompleted,
        wakeUpCheckPassed: wakeUpCheckPassed,
        emergencyStopped: isEmergency,
        finalVolumePercent: finalVolumePercent,
        finalStatus: status,
        localDate: RoutineDailyLogRecord.formatDateKey(ts),
        wakeHour: ts.hour,
        wakeMinute: ts.minute,
        createdAt: _nowProvider(),
      ),
    );
  }

  Future<AlarmLog?> attachRoutineCompletion({
    required int alarmLogId,
    required int routineCompletionPercent,
  }) async {
    final existing = await logRepository.fetchById(alarmLogId);
    if (existing == null) return null;
    return logRepository.updateLog(
      existing.copyWith(
        routineCompletionPercent: routineCompletionPercent.clamp(0, 100),
      ),
    );
  }
}
