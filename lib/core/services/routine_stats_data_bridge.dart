import 'package:material_ui/material_ui.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm_log.dart';
import 'package:wakequest/core/models/routine_models.dart';
import 'package:wakequest/core/repositories/alarm_log_repository.dart';
import 'package:wakequest/core/repositories/routine_daily_log_repository.dart';
import 'package:wakequest/core/repositories/routine_repository.dart';
import 'package:wakequest/core/services/alarm_flow_telemetry_recorder.dart';
import 'package:wakequest/core/services/alarm_statistics_service.dart';
import 'package:wakequest/features/ringing/presentation/widgets/alarm_completion_summary_sheet.dart';
import 'package:wakequest/features/routine_stats/models/routine_stats_models.dart';

/// Contract connecting Routine & Statistics UI screens to local persistence.
abstract class RoutineStatsRepositoryPort {
  Future<List<RoutineChecklistItem>> loadTodayChecklist({DateTime? date});
  Future<List<WakeUpHistoryEntry>> loadWakeUpHistory({
    int days = 7,
    DateTime? referenceDate,
  });
  Future<void> setItemCompleted({
    required int itemId,
    required bool completed,
    DateTime? date,
    int? alarmLogId,
  });
  Future<void> setItemSkipped({
    required int itemId,
    required bool skipped,
    DateTime? date,
    int? alarmLogId,
  });
  Future<RoutineChecklistItem> addRoutineItem(RoutineChecklistItem draft);
  Future<void> resetChecklistForDate({DateTime? date});
  Future<int?> recordAlarmCompletion(
    AlarmCompletionSummary summary, {
    int? alarmId,
  });
}

/// Offline SQLite implementation bridging `SqliteRoutineRepository`,
/// `SqliteRoutineDailyLogRepository`, `AlarmStatisticsService`, and
/// `AlarmFlowTelemetryRecorder` into [RoutineStatsPage] and [WakeQuestApp].
class SqliteRoutineStatsBridge implements RoutineStatsRepositoryPort {
  SqliteRoutineStatsBridge({
    required this.database,
    SqliteRoutineRepository? routineRepository,
    SqliteRoutineDailyLogRepository? dailyLogRepository,
    SqliteAlarmLogRepository? alarmLogRepository,
    AlarmStatisticsService? statisticsService,
    AlarmFlowTelemetryRecorder? telemetryRecorder,
    DateTime Function()? nowProvider,
  })  : _nowProvider = nowProvider ?? DateTime.now,
        _routineRepository = routineRepository ??
            SqliteRoutineRepository(
              database: database,
              nowProvider: nowProvider,
            ),
        _dailyLogRepository = dailyLogRepository ??
            SqliteRoutineDailyLogRepository(
              database: database,
              routineRepository: routineRepository,
              nowProvider: nowProvider,
            ),
        _statisticsService = statisticsService ??
            AlarmStatisticsService(
              database: database,
              nowProvider: nowProvider,
            ),
        _telemetryRecorder = telemetryRecorder ??
            AlarmFlowTelemetryRecorder(
              logRepository: alarmLogRepository ??
                  SqliteAlarmLogRepository(database: database),
              nowProvider: nowProvider,
            );

  final WakeQuestDatabase database;
  final SqliteRoutineRepository _routineRepository;
  final SqliteRoutineDailyLogRepository _dailyLogRepository;
  final AlarmStatisticsService _statisticsService;
  final AlarmFlowTelemetryRecorder _telemetryRecorder;
  final DateTime Function() _nowProvider;

  static IconData iconForCode(String code) {
    return switch (code.trim().toLowerCase()) {
      'water' => Icons.water_drop_rounded,
      'bed' => Icons.bed_rounded,
      'stretch' => Icons.self_improvement_rounded,
      'hygiene' => Icons.clean_hands_rounded,
      'note' => Icons.edit_note_rounded,
      'breakfast' => Icons.breakfast_dining_rounded,
      'book' => Icons.menu_book_rounded,
      _ => Icons.wb_sunny_rounded,
    };
  }

  static String codeForIcon(IconData icon) {
    if (icon == Icons.water_drop_rounded) return 'water';
    if (icon == Icons.bed_rounded) return 'bed';
    if (icon == Icons.self_improvement_rounded) return 'stretch';
    if (icon == Icons.clean_hands_rounded) return 'hygiene';
    if (icon == Icons.edit_note_rounded) return 'note';
    if (icon == Icons.breakfast_dining_rounded) return 'breakfast';
    if (icon == Icons.menu_book_rounded) return 'book';
    return 'sun';
  }

  static String _dayShortId(DateTime dt) {
    return switch (dt.weekday) {
      DateTime.monday => 'Sen',
      DateTime.tuesday => 'Sel',
      DateTime.wednesday => 'Rab',
      DateTime.thursday => 'Kam',
      DateTime.friday => 'Jum',
      DateTime.saturday => 'Sab',
      DateTime.sunday => 'Min',
      _ => 'Har',
    };
  }

  static String _formatDateLabel(DateTime dt, DateTime now) {
    final todayKey = RoutineDailyLogRecord.formatDateKey(now);
    final yesterdayKey = RoutineDailyLogRecord.formatDateKey(
      now.subtract(const Duration(days: 1)),
    );
    final key = RoutineDailyLogRecord.formatDateKey(dt);
    if (key == todayKey) return 'Hari ini';
    if (key == yesterdayKey) return 'Kemarin';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${dt.day} ${months[(dt.month - 1).clamp(0, 11)]}';
  }

  @override
  Future<List<RoutineChecklistItem>> loadTodayChecklist({
    DateTime? date,
  }) async {
    final targetDate = date ?? _nowProvider();
    final snapshot = await _dailyLogRepository.fetchDailySnapshot(targetDate);
    return snapshot.items.map((item) {
      final status = snapshot.statusFor(item.id);
      return RoutineChecklistItem(
        id: item.id,
        title: item.title,
        orderIndex: item.orderIndex,
        durationMin: item.durationMin,
        isEnabled: item.isEnabled,
        isCompleted: status == RoutineLogStatus.done,
        isSkipped: status == RoutineLogStatus.skipped,
        icon: iconForCode(item.iconCode),
      );
    }).toList(growable: false);
  }

  @override
  Future<List<WakeUpHistoryEntry>> loadWakeUpHistory({
    int days = 7,
    DateTime? referenceDate,
  }) async {
    final now = referenceDate ?? _nowProvider();
    final report = await _statisticsService.computePeriodStats(
      days: days,
      referenceDate: now,
    );

    return report.logs.map((log) {
      final ts = log.dismissedAt ?? log.firedAt ?? log.scheduledAt;
      return WakeUpHistoryEntry(
        id: log.id,
        dayShort: _dayShortId(ts),
        dateLabel: _formatDateLabel(ts, now),
        wakeHour: log.effectiveWakeHour,
        wakeMinute: log.effectiveWakeMinute,
        alarmLabel: log.alarmLabelSnapshot.trim().isEmpty
            ? 'Alarm WakeQuest'
            : log.alarmLabelSnapshot.trim(),
        snoozeCount: log.snoozeCount,
        challengesCompleted: log.challengesCompletedCount > 0
            ? log.challengesCompletedCount
            : (log.challengeCompleted ? 1 : 0),
        challengesTotal: log.challengesTotal > 0
            ? log.challengesTotal
            : (log.challengeCompleted ? 1 : 0),
        routineCompletionPercent: log.routineCompletionPercent,
        wakeUpCheckPassed: log.wakeUpCheckPassed,
        emergencyStopped: log.emergencyStopped ||
            log.finalStatus == AlarmLogStatus.emergencyStopped,
      );
    }).toList(growable: false);
  }

  @override
  Future<void> setItemCompleted({
    required int itemId,
    required bool completed,
    DateTime? date,
    int? alarmLogId,
  }) async {
    await _dailyLogRepository.setItemStatus(
      date: date ?? _nowProvider(),
      routineItemId: itemId,
      status: completed ? RoutineLogStatus.done : RoutineLogStatus.pending,
      alarmLogId: alarmLogId,
    );
  }

  @override
  Future<void> setItemSkipped({
    required int itemId,
    required bool skipped,
    DateTime? date,
    int? alarmLogId,
  }) async {
    await _dailyLogRepository.setItemStatus(
      date: date ?? _nowProvider(),
      routineItemId: itemId,
      status: skipped ? RoutineLogStatus.skipped : RoutineLogStatus.pending,
      alarmLogId: alarmLogId,
    );
  }

  @override
  Future<RoutineChecklistItem> addRoutineItem(
    RoutineChecklistItem draft,
  ) async {
    final created = await _routineRepository.addItem(
      title: draft.title,
      durationMin: draft.durationMin,
      iconCode: codeForIcon(draft.icon),
      isEnabled: draft.isEnabled,
    );
    return RoutineChecklistItem(
      id: created.id,
      title: created.title,
      orderIndex: created.orderIndex,
      durationMin: created.durationMin,
      isEnabled: created.isEnabled,
      icon: iconForCode(created.iconCode),
    );
  }

  @override
  Future<void> resetChecklistForDate({DateTime? date}) async {
    await _dailyLogRepository.resetDate(date ?? _nowProvider());
  }

  @override
  Future<int?> recordAlarmCompletion(
    AlarmCompletionSummary summary, {
    int? alarmId,
  }) async {
    final saved = await _telemetryRecorder.recordFlowSummary(
      alarmId: alarmId,
      summary: summary,
    );
    return saved.id;
  }
}
