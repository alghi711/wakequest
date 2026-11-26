import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/database_migrations.dart';
import 'package:wakequest/core/database/database_schema.dart';

void main() {
  sqfliteFfiInit();

  test('migrates v5 -> v6: compacts gapped sequence_order, normalizes is_required, and guards invalid inserts',
      () async {
    final db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 5,
        onConfigure: DatabaseMigrations.onConfigure,
        onCreate: (db, version) async {
          await DatabaseMigrations.onUpgrade(db, 0, 5);
        },
      ),
    );

    final iso = DateTime(2026, 11, 26, 6, 0).toIso8601String();
    final alarmId = await db.insert(DbTables.alarms, {
      'label': 'Kombinasi Legacy',
      'hour': 6,
      'minute': 0,
      'created_at': iso,
      'updated_at': iso,
    });
    final challengeRows = await db.query(DbTables.challenges, limit: 2);
    final c1 = challengeRows[0]['id'] as int;
    final c2 = challengeRows[1]['id'] as int;

    // Insert gapped sequence_order (3, 9) and non-boolean is_required (5, 0)
    await db.insert(DbTables.alarmChallenges, {
      'alarm_id': alarmId,
      'challenge_id': c1,
      'difficulty': 'MEDIUM',
      'sequence_order': 3,
      'is_required': 5,
      'config_json': '{}',
      'created_at': iso,
    });
    await db.insert(DbTables.alarmChallenges, {
      'alarm_id': alarmId,
      'challenge_id': c2,
      'difficulty': 'EASY',
      'sequence_order': 9,
      'is_required': 0,
      'config_json': '{}',
      'created_at': iso,
    });

    await DatabaseMigrations.onUpgrade(db, 5, DatabaseMigrations.currentVersion);

    final migrated = await db.query(
      DbTables.alarmChallenges,
      where: 'alarm_id = ?',
      whereArgs: [alarmId],
      orderBy: 'sequence_order ASC',
    );
    expect(migrated, hasLength(2));
    expect(migrated[0]['sequence_order'], 1);
    expect(migrated[0]['is_required'], 1);
    expect(migrated[1]['sequence_order'], 2);
    expect(migrated[1]['is_required'], 0);

    // Trigger must abort invalid is_required = 2
    await expectLater(
      () => db.insert(DbTables.alarmChallenges, {
        'alarm_id': alarmId,
        'challenge_id': c1,
        'difficulty': 'EASY',
        'sequence_order': 3,
        'is_required': 2,
        'config_json': '{}',
        'created_at': iso,
      }),
      throwsA(isA<DatabaseException>()),
    );

    await db.close();
  });
}
