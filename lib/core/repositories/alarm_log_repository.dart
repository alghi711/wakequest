import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm_log.dart';

/// SQLite persistence layer for `alarm_logs` history records.
class SqliteAlarmLogRepository {
  const SqliteAlarmLogRepository({required this.database});

  final WakeQuestDatabase database;

  Future<AlarmLog> insertLog(AlarmLog log) async {
    final db = await database.open();
    final id = await db.insert(DbTables.alarmLogs, log.toDbMap());
    return log.copyWith(id: id);
  }

  Future<AlarmLog> updateLog(AlarmLog log) async {
    final db = await database.open();
    await db.update(
      DbTables.alarmLogs,
      log.toDbMap(),
      where: 'id = ?',
      whereArgs: [log.id],
    );
    return log;
  }

  Future<AlarmLog?> fetchById(int id) async {
    final db = await database.open();
    final rows = await db.query(
      DbTables.alarmLogs,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return AlarmLog.fromDbMap(rows.first);
  }

  Future<List<AlarmLog>> fetchRecent({
    int limit = 50,
    AlarmLogStatus? status,
  }) async {
    final db = await database.open();
    final rows = await db.query(
      DbTables.alarmLogs,
      where: status != null ? 'final_status = ?' : null,
      whereArgs: status != null ? [status.code] : null,
      orderBy: 'created_at DESC, id DESC',
      limit: limit,
    );
    return rows.map(AlarmLog.fromDbMap).toList(growable: false);
  }

  Future<List<AlarmLog>> fetchByAlarmId(int alarmId, {int limit = 30}) async {
    final db = await database.open();
    final rows = await db.query(
      DbTables.alarmLogs,
      where: 'alarm_id = ?',
      whereArgs: [alarmId],
      orderBy: 'created_at DESC, id DESC',
      limit: limit,
    );
    return rows.map(AlarmLog.fromDbMap).toList(growable: false);
  }

  Future<List<AlarmLog>> fetchInDateRange(DateTime start, DateTime end) async {
    final db = await database.open();
    final rows = await db.query(
      DbTables.alarmLogs,
      where: 'created_at >= ? AND created_at <= ?',
      whereArgs: [start.toIso8601String(), end.toIso8601String()],
      orderBy: 'created_at DESC, id DESC',
    );
    return rows.map(AlarmLog.fromDbMap).toList(growable: false);
  }
}
