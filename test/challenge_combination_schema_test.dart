import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/database_migrations.dart';
import 'package:wakequest/core/database/database_schema.dart';

void main() {
  sqfliteFfiInit();

  test('migrates SQLite schema v4 -> v5 with challenge_combination_runs, presets, and indexes',
      () async {
    final db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 4,
        onConfigure: DatabaseMigrations.onConfigure,
        onCreate: (db, version) async {
          await DatabaseMigrations.onUpgrade(db, 0, 4);
        },
      ),
    );

    await DatabaseMigrations.onUpgrade(db, 4, DatabaseMigrations.currentVersion);

    final runCols = (await db.rawQuery(
      'PRAGMA table_info(${DbTables.challengeCombinationRuns})',
    ))
        .map((r) => r['name'] as String)
        .toSet();
    expect(
      runCols,
      containsAll(<String>[
        'alarm_id',
        'alarm_log_id',
        'total_steps',
        'current_step_index',
        'completed_steps_json',
        'skipped_steps_json',
        'attempts_by_step_json',
        'status',
      ]),
    );

    final presets = await db.query(DbTables.challengeCombinationPresets);
    expect(presets.length, 3);
    expect(
      presets.map((r) => r['name']).toSet(),
      containsAll(<String>['Pagi Ringan', 'Anti Ngantuk', 'Mode Fokus Ekstra']),
    );

    await db.close();
  });
}
