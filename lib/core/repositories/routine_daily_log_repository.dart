import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/routine_models.dart';
import 'package:wakequest/core/repositories/routine_repository.dart';

class DailyRoutineSnapshot {
  const DailyRoutineSnapshot({
    required this.dateKey,
    required this.items,
    required this.statusByItemId,
  });

  final String dateKey;
  final List<RoutineItemRecord> items;
  final Map<int, RoutineLogStatus> statusByItemId;

  int get totalEnabledCount => items.length;

  int get completedCount => items
      .where((i) => statusByItemId[i.id] == RoutineLogStatus.done)
      .length;

  int get skippedCount => items
      .where((i) => statusByItemId[i.id] == RoutineLogStatus.skipped)
      .length;

  int get completionPercent {
    if (items.isEmpty) return 0;
    return ((completedCount * 100) / items.length).round();
  }

  RoutineLogStatus statusFor(int itemId) =>
      statusByItemId[itemId] ?? RoutineLogStatus.pending;
}

/// Offline SQLite repository for daily Morning Routine check-off logs
/// (`routine_daily_logs` + linked `routine_logs` and `alarm_logs` percentage sync).
class SqliteRoutineDailyLogRepository {
  SqliteRoutineDailyLogRepository({
    required this.database,
    SqliteRoutineRepository? routineRepository,
    DateTime Function()? nowProvider,
  })  : _routineRepository =
            routineRepository ?? SqliteRoutineRepository(database: database),
        _nowProvider = nowProvider ?? DateTime.now;

  final WakeQuestDatabase database;
  final SqliteRoutineRepository _routineRepository;
  final DateTime Function() _nowProvider;

  Future<RoutineDailyLogRecord> setItemStatus({
    required DateTime date,
    required int routineItemId,
    required RoutineLogStatus status,
    int? alarmLogId,
  }) async {
    final now = _nowProvider();
    final dateKey = RoutineDailyLogRecord.formatDateKey(date);
    final completedAt =
        status == RoutineLogStatus.done ? now.toIso8601String() : null;
    final db = await database.open();

    late int recordId;
    await db.transaction((txn) async {
      final existing = await txn.query(
        DbTables.routineDailyLogs,
        columns: ['id'],
        where: 'log_date = ? AND routine_item_id = ?',
        whereArgs: [dateKey, routineItemId],
        limit: 1,
      );

      if (existing.isNotEmpty) {
        recordId = existing.first['id'] as int;
        await txn.update(
          DbTables.routineDailyLogs,
          {
            'alarm_log_id': alarmLogId,
            'status': status.code,
            'completed_at': completedAt,
            'updated_at': now.toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [recordId],
        );
      } else {
        recordId = await txn.insert(DbTables.routineDailyLogs, {
          'log_date': dateKey,
          'routine_item_id': routineItemId,
          'alarm_log_id': alarmLogId,
          'status': status.code,
          'completed_at': completedAt,
          'updated_at': now.toIso8601String(),
        });
      }

      if (alarmLogId != null && alarmLogId > 0) {
        await txn.delete(
          DbTables.routineLogs,
          where: 'alarm_log_id = ? AND routine_item_id = ?',
          whereArgs: [alarmLogId, routineItemId],
        );
        if (status != RoutineLogStatus.pending) {
          await txn.insert(DbTables.routineLogs, {
            'alarm_log_id': alarmLogId,
            'routine_item_id': routineItemId,
            'completed_at': completedAt,
            'status': status.code,
          });
        }
      }
    });

    if (alarmLogId != null && alarmLogId > 0) {
      final snapshot = await fetchDailySnapshot(date);
      await db.update(
        DbTables.alarmLogs,
        {'routine_completion_percent': snapshot.completionPercent},
        where: 'id = ?',
        whereArgs: [alarmLogId],
      );
    }

    return RoutineDailyLogRecord(
      id: recordId,
      logDate: dateKey,
      routineItemId: routineItemId,
      alarmLogId: alarmLogId,
      status: status,
      completedAt: status == RoutineLogStatus.done ? now : null,
      updatedAt: now,
    );
  }

  Future<DailyRoutineSnapshot> fetchDailySnapshot(
    DateTime date, {
    int? routineId,
  }) async {
    final dateKey = RoutineDailyLogRecord.formatDateKey(date);
    final items = await _routineRepository.fetchItems(
      routineId: routineId,
      enabledOnly: true,
    );
    final db = await database.open();
    final rows = await db.query(
      DbTables.routineDailyLogs,
      where: 'log_date = ?',
      whereArgs: [dateKey],
    );

    final statusMap = <int, RoutineLogStatus>{};
    for (final row in rows) {
      final itemId = row['routine_item_id'] as int;
      statusMap[itemId] = RoutineLogStatus.fromCode(row['status'] as String?);
    }

    return DailyRoutineSnapshot(
      dateKey: dateKey,
      items: items,
      statusByItemId: Map<int, RoutineLogStatus>.unmodifiable(statusMap),
    );
  }

  Future<void> resetDate(DateTime date) async {
    final dateKey = RoutineDailyLogRecord.formatDateKey(date);
    final db = await database.open();
    await db.delete(
      DbTables.routineDailyLogs,
      where: 'log_date = ?',
      whereArgs: [dateKey],
    );
  }

  Future<Map<String, int>> fetchDailyDoneCounts({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final startKey = RoutineDailyLogRecord.formatDateKey(startDate);
    final endKey = RoutineDailyLogRecord.formatDateKey(endDate);
    final db = await database.open();
    final rows = await db.rawQuery('''
      SELECT log_date, COUNT(*) AS done_count
      FROM ${DbTables.routineDailyLogs}
      WHERE log_date >= ? AND log_date <= ? AND status = ?
      GROUP BY log_date
      ORDER BY log_date DESC
    ''', [startKey, endKey, RoutineLogStatus.done.code]);

    final out = <String, int>{};
    for (final row in rows) {
      out[row['log_date'] as String] = (row['done_count'] as num).toInt();
    }
    return Map<String, int>.unmodifiable(out);
  }
}
