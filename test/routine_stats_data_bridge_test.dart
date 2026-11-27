import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/services/routine_stats_data_bridge.dart';
import 'package:wakequest/features/ringing/presentation/alarm_ring_page.dart';
import 'package:wakequest/features/ringing/presentation/widgets/alarm_completion_summary_sheet.dart';
import 'package:wakequest/features/routine_stats/models/routine_stats_models.dart';
import 'package:wakequest/features/routine_stats/presentation/routine_stats_page.dart';

class _InMemoryRoutineStatsPort implements RoutineStatsRepositoryPort {
  final List<RoutineChecklistItem> items = [
    const RoutineChecklistItem(
      id: 1,
      title: 'Minum Air SQLite',
      orderIndex: 0,
      durationMin: 2,
    ),
    const RoutineChecklistItem(
      id: 2,
      title: 'Stretching SQLite',
      orderIndex: 1,
      durationMin: 5,
    ),
  ];
  final List<WakeUpHistoryEntry> history = [
    const WakeUpHistoryEntry(
      id: 101,
      dayShort: 'Jum',
      dateLabel: 'Hari ini',
      wakeHour: 5,
      wakeMinute: 35,
      alarmLabel: 'Alarm Lokal',
      snoozeCount: 0,
      challengesCompleted: 1,
      challengesTotal: 1,
      routineCompletionPercent: 100,
    ),
  ];
  final List<(int itemId, bool completed)> completedCalls = [];
  final List<int> queriedDayRanges = [];

  @override
  Future<RoutineChecklistItem> addRoutineItem(RoutineChecklistItem draft) async {
    items.add(draft);
    return draft;
  }

  @override
  Future<List<RoutineChecklistItem>> loadTodayChecklist({DateTime? date}) async =>
      List<RoutineChecklistItem>.from(items);

  @override
  Future<List<WakeUpHistoryEntry>> loadWakeUpHistory({
    int days = 7,
    DateTime? referenceDate,
  }) async {
    queriedDayRanges.add(days);
    return List<WakeUpHistoryEntry>.from(history);
  }

  @override
  Future<int?> recordAlarmCompletion(
    AlarmCompletionSummary summary, {
    int? alarmId,
  }) async =>
      101;

  @override
  Future<void> resetChecklistForDate({DateTime? date}) async {}

  @override
  Future<void> setItemCompleted({
    required int itemId,
    required bool completed,
    DateTime? date,
    int? alarmLogId,
  }) async {
    completedCalls.add((itemId, completed));
  }

  @override
  Future<void> setItemSkipped({
    required int itemId,
    required bool skipped,
    DateTime? date,
    int? alarmLogId,
  }) async {}
}

void main() {
  sqfliteFfiInit();

  test('SqliteRoutineStatsBridge round-trips routines, check-offs, and alarm history in SQLite',
      () async {
    final now = DateTime(2026, 11, 27, 6, 0);
    final database = WakeQuestDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    final bridge = SqliteRoutineStatsBridge(
      database: database,
      nowProvider: () => now,
    );

    final checklist = await bridge.loadTodayChecklist(date: now);
    expect(checklist, hasLength(5));

    await bridge.setItemCompleted(
      itemId: checklist.first.id,
      completed: true,
      date: now,
    );
    final reloaded = await bridge.loadTodayChecklist(date: now);
    expect(reloaded.first.isCompleted, isTrue);

    await bridge.addRoutineItem(
      const RoutineChecklistItem(
        id: 0,
        title: 'Sarapan Sehat',
        orderIndex: 5,
        durationMin: 10,
        icon: Icons.breakfast_dining_rounded,
      ),
    );
    expect(await bridge.loadTodayChecklist(date: now), hasLength(6));

    await bridge.recordAlarmCompletion(
      AlarmCompletionSummary(
        alarmLabel: 'Kerja Pagi',
        dismissedAt: now,
        action: AlarmRingAction.startChallenge,
        snoozeCount: 1,
        challengesCompleted: 2,
        totalChallenges: 2,
      ),
    );

    final history = await bridge.loadWakeUpHistory(days: 7, referenceDate: now);
    expect(history, hasLength(1));
    expect(history.first.alarmLabel, 'Kerja Pagi');
    expect(history.first.dateLabel, 'Hari ini');
    expect(history.first.snoozeCount, 1);

    await database.close();
  });

  testWidgets(
      'RoutineStatsPage hydrates live routine & stats from repositoryPort and forwards mutations',
      (tester) async {
    final port = _InMemoryRoutineStatsPort();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: RoutineStatsPage(repositoryPort: port),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Minum Air SQLite'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('routine-checkbox-1')));
    await tester.pumpAndSettle();
    expect(port.completedCalls, [(1, true)]);

    // Switch to Statistics tab & change period to 30 days
    await tester.tap(find.byKey(const ValueKey('tab-wake-stats')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Alarm Lokal'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('stats-filter-30')));
    await tester.pumpAndSettle();
    expect(port.queriedDayRanges, contains(30));
  });
}
