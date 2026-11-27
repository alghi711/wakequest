import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm_log.dart';
import 'package:wakequest/core/models/routine_models.dart';

class DailyWakeUpBucket {
  const DailyWakeUpBucket({
    required this.dateKey,
    required this.alarmCount,
    required this.averageWakeHour,
    required this.averageWakeMinute,
    required this.totalSnoozes,
    required this.challengesPassedCount,
    required this.emergencyStopCount,
    required this.routineCompletionPercent,
  });

  final String dateKey;
  final int alarmCount;
  final int averageWakeHour;
  final int averageWakeMinute;
  final int totalSnoozes;
  final int challengesPassedCount;
  final int emergencyStopCount;
  final int routineCompletionPercent;

  String get formattedWakeTime =>
      '${averageWakeHour.toString().padLeft(2, '0')}:${averageWakeMinute.toString().padLeft(2, '0')}';

  bool get hadZeroSnooze => alarmCount > 0 && totalSnoozes == 0 && emergencyStopCount == 0;
}

class PeriodStatisticsReport {
  const PeriodStatisticsReport({
    required this.periodDays,
    required this.totalEvents,
    required this.averageWakeTimeLabel,
    required this.earliestWakeTimeLabel,
    required this.latestWakeTimeLabel,
    required this.totalSnoozes,
    required this.averageSnoozesPerEvent,
    required this.zeroSnoozeDaysCount,
    required this.challengeSuccessPercent,
    required this.emergencyStopCount,
    required this.routineAveragePercent,
    required this.currentStreakDays,
    required this.dailyBuckets,
    required this.logs,
  });

  final int periodDays;
  final int totalEvents;
  final String averageWakeTimeLabel;
  final String earliestWakeTimeLabel;
  final String latestWakeTimeLabel;
  final int totalSnoozes;
  final double averageSnoozesPerEvent;
  final int zeroSnoozeDaysCount;
  final int challengeSuccessPercent;
  final int emergencyStopCount;
  final int routineAveragePercent;
  final int currentStreakDays;
  final List<DailyWakeUpBucket> dailyBuckets;
  final List<AlarmLog> logs;

  bool get isEmpty => totalEvents == 0;
}

/// Offline SQLite analytics aggregator computing daily, weekly (7-day), and
/// monthly (30-day) wake-up time, snooze, challenge success, and routine metrics.
class AlarmStatisticsService {
  AlarmStatisticsService({
    required this.database,
    DateTime Function()? nowProvider,
  }) : _nowProvider = nowProvider ?? DateTime.now;

  final WakeQuestDatabase database;
  final DateTime Function() _nowProvider;

  Future<DailyWakeUpBucket?> computeDailyStats(DateTime date) async {
    final dateKey = RoutineDailyLogRecord.formatDateKey(date);
    final db = await database.open();
    final rows = await db.query(
      DbTables.alarmLogs,
      where: 'local_date = ? AND final_status != ?',
      whereArgs: [dateKey, AlarmLogStatus.scheduled.code],
      orderBy: 'created_at DESC',
    );
    if (rows.isEmpty) return null;
    final logs = rows.map(AlarmLog.fromDbMap).toList(growable: false);
    return _aggregateDay(dateKey, logs);
  }

  Future<PeriodStatisticsReport> computeWeeklyStats({
    DateTime? referenceDate,
  }) {
    return computePeriodStats(days: 7, referenceDate: referenceDate);
  }

  Future<PeriodStatisticsReport> computePeriodStats({
    required int days,
    DateTime? referenceDate,
  }) async {
    final safeDays = days.clamp(1, 365);
    final end = referenceDate ?? _nowProvider();
    final start = end.subtract(Duration(days: safeDays - 1));
    final startKey = RoutineDailyLogRecord.formatDateKey(start);
    final endKey = RoutineDailyLogRecord.formatDateKey(end);

    final db = await database.open();
    final rows = await db.query(
      DbTables.alarmLogs,
      where: 'local_date >= ? AND local_date <= ? AND final_status != ?',
      whereArgs: [startKey, endKey, AlarmLogStatus.scheduled.code],
      orderBy: 'local_date DESC, created_at DESC, id DESC',
    );

    final logs = rows.map(AlarmLog.fromDbMap).toList(growable: false);
    if (logs.isEmpty) {
      return PeriodStatisticsReport(
        periodDays: safeDays,
        totalEvents: 0,
        averageWakeTimeLabel: '--:--',
        earliestWakeTimeLabel: '--:--',
        latestWakeTimeLabel: '--:--',
        totalSnoozes: 0,
        averageSnoozesPerEvent: 0.0,
        zeroSnoozeDaysCount: 0,
        challengeSuccessPercent: 0,
        emergencyStopCount: 0,
        routineAveragePercent: 0,
        currentStreakDays: 0,
        dailyBuckets: const <DailyWakeUpBucket>[],
        logs: const <AlarmLog>[],
      );
    }

    final grouped = <String, List<AlarmLog>>{};
    for (final log in logs) {
      grouped.putIfAbsent(log.effectiveLocalDate, () => <AlarmLog>[]).add(log);
    }

    final sortedKeys = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
    final buckets = <DailyWakeUpBucket>[
      for (final key in sortedKeys) _aggregateDay(key, grouped[key]!),
    ];

    var totalMinutes = 0;
    var earliestMin = 24 * 60;
    var latestMin = -1;
    var totalSnoozes = 0;
    var challengeWins = 0;
    var emergencyStops = 0;
    var routineSum = 0;

    for (final log in logs) {
      final mins = (log.effectiveWakeHour * 60) + log.effectiveWakeMinute;
      totalMinutes += mins;
      if (mins < earliestMin) earliestMin = mins;
      if (mins > latestMin) latestMin = mins;
      totalSnoozes += log.snoozeCount;
      if (log.emergencyStopped ||
          log.finalStatus == AlarmLogStatus.emergencyStopped) {
        emergencyStops++;
      } else if (log.challengeCompleted ||
          log.finalStatus == AlarmLogStatus.dismissed) {
        challengeWins++;
      }
      routineSum += log.routineCompletionPercent;
    }

    final avgMin = (totalMinutes / logs.length).round();
    final zeroSnoozeDays = buckets.where((b) => b.hadZeroSnooze).length;

    // Streak: consecutive recent days with >=1 successful wake-up and 0 emergency stops
    var streak = 0;
    for (final bucket in buckets) {
      if (bucket.emergencyStopCount == 0 && bucket.challengesPassedCount > 0) {
        streak++;
      } else {
        break;
      }
    }

    return PeriodStatisticsReport(
      periodDays: safeDays,
      totalEvents: logs.length,
      averageWakeTimeLabel: _formatMinutes(avgMin),
      earliestWakeTimeLabel: _formatMinutes(earliestMin),
      latestWakeTimeLabel: _formatMinutes(latestMin),
      totalSnoozes: totalSnoozes,
      averageSnoozesPerEvent: totalSnoozes / logs.length,
      zeroSnoozeDaysCount: zeroSnoozeDays,
      challengeSuccessPercent: ((challengeWins * 100) / logs.length).round(),
      emergencyStopCount: emergencyStops,
      routineAveragePercent: (routineSum / logs.length).round(),
      currentStreakDays: streak,
      dailyBuckets: List<DailyWakeUpBucket>.unmodifiable(buckets),
      logs: List<AlarmLog>.unmodifiable(logs),
    );
  }

  DailyWakeUpBucket _aggregateDay(String dateKey, List<AlarmLog> dayLogs) {
    var minsSum = 0;
    var snoozes = 0;
    var passed = 0;
    var emergencies = 0;
    var routineMax = 0;

    for (final log in dayLogs) {
      minsSum += (log.effectiveWakeHour * 60) + log.effectiveWakeMinute;
      snoozes += log.snoozeCount;
      if (log.emergencyStopped ||
          log.finalStatus == AlarmLogStatus.emergencyStopped) {
        emergencies++;
      } else if (log.challengeCompleted ||
          log.finalStatus == AlarmLogStatus.dismissed) {
        passed++;
      }
      if (log.routineCompletionPercent > routineMax) {
        routineMax = log.routineCompletionPercent;
      }
    }

    final avgMin = (minsSum / dayLogs.length).round();
    return DailyWakeUpBucket(
      dateKey: dateKey,
      alarmCount: dayLogs.length,
      averageWakeHour: (avgMin ~/ 60).clamp(0, 23),
      averageWakeMinute: (avgMin % 60).clamp(0, 59),
      totalSnoozes: snoozes,
      challengesPassedCount: passed,
      emergencyStopCount: emergencies,
      routineCompletionPercent: routineMax,
    );
  }

  static String _formatMinutes(int totalMin) {
    final h = (totalMin ~/ 60).clamp(0, 23);
    final m = (totalMin % 60).clamp(0, 59);
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }
}
