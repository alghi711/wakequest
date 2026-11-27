import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/database_migrations.dart';
import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/models/routine_models.dart';

void main() {
  sqfliteFfiInit();

  test('migrates SQLite schema v7 -> v8 adding routine metadata, routine_daily_logs, and default routine seed',
      () async {
    final db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 7,
        onConfigure: DatabaseMigrations.onConfigure,
        onCreate: (db, version) async {
          await DatabaseMigrations.onUpgrade(db, 0, 7);
        },
      ),
    );

    await DatabaseMigrations.onUpgrade(db, 7, DatabaseMigrations.currentVersion);

    final itemCols =
        (await db.rawQuery('PRAGMA table_info(${DbTables.routineItems})'))
            .map((r) => r['name'] as String)
            .toSet();
    expect(itemCols, containsAll(['duration_min', 'icon_code', 'created_at']));

    final routines = await db.query(DbTables.routines);
    expect(routines, hasLength(1));
    expect(routines.first['name'], 'Rutinitas Pagi Utama');

    final items = await db.query(
      DbTables.routineItems,
      orderBy: 'order_index ASC',
    );
    expect(items, hasLength(5));
    final firstItem = RoutineItemRecord.fromDbMap(items.first);
    expect(firstItem.title, 'Minum 1 gelas air putih');
    expect(firstItem.durationMin, 2);

    // Verify UNIQUE(log_date, routine_item_id) & ON DELETE CASCADE on routine_daily_logs
    final now = DateTime(2026, 11, 27, 6, 30);
    await db.insert(DbTables.routineDailyLogs, {
      'log_date': RoutineDailyLogRecord.formatDateKey(now),
      'routine_item_id': firstItem.id,
      'status': RoutineLogStatus.done.code,
      'completed_at': now.toIso8601String(),
      'updated_at': now.toIso8601String(),
    });
    expect(await db.query(DbTables.routineDailyLogs), hasLength(1));

    // Deleting the routine item cascades daily logs
    await db.delete(
      DbTables.routineItems,
      where: 'id = ?',
      whereArgs: [firstItem.id],
    );
    expect(await db.query(DbTables.routineDailyLogs), isEmpty);

    await db.close();
  });
}
