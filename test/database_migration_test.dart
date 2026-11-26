import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/database/wakequest_database.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  group('WakeQuestDatabase schema & migrations', () {
    late WakeQuestDatabase wakeDb;
    late Database db;

    setUp(() async {
      wakeDb = WakeQuestDatabase(
        factory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      db = await wakeDb.open();
    });

    tearDown(() async {
      await wakeDb.close();
    });

    test('creates all 11 PRD tables and enables foreign keys', () async {
      final fkResult = await db.rawQuery('PRAGMA foreign_keys');
      expect(fkResult.first.values.first, 1);

      final rows = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      final tableNames = rows.map((r) => r['name'] as String).toSet();

      for (final table in DbTables.all) {
        expect(tableNames, contains(table), reason: 'Missing table $table');
      }
    });

    test('seeds all 6 challenge types and default app_settings', () async {
      final challenges = await db.query(DbTables.challenges);
      final codes = challenges.map((c) => c['code'] as String).toSet();
      expect(codes, {'MATH', 'MEMORY', 'PUZZLE', 'TYPING', 'QR', 'PHOTO'});

      final settings = await db.query(DbTables.appSettings);
      expect(settings.length, 1);
      expect(settings.first['default_snooze_minutes'], 5);
      expect(settings.first['max_snooze_count'], 3);
      expect(settings.first['safe_volume_limit'], 80);
    });

    test('enforces alarm check constraints and cascades alarm_challenges delete',
        () async {
      final now = DateTime.now().toIso8601String();
      final alarmId = await db.insert(DbTables.alarms, {
        'label': 'Bangun Subuh',
        'hour': 5,
        'minute': 30,
        'days_of_week_json': '[1,2,3,4,5]',
        'repeat_enabled': 1,
        'enabled': 1,
        'created_at': now,
        'updated_at': now,
      });

      final mathRows = await db.query(
        DbTables.challenges,
        where: 'code = ?',
        whereArgs: ['MATH'],
      );
      final mathId = mathRows.first['id'] as int;

      await db.insert(DbTables.alarmChallenges, {
        'alarm_id': alarmId,
        'challenge_id': mathId,
        'difficulty': 'MEDIUM',
        'sequence_order': 1,
        'is_required': 1,
        'config_json': '{}',
        'created_at': now,
      });

      final beforeDelete = await db.query(
        DbTables.alarmChallenges,
        where: 'alarm_id = ?',
        whereArgs: [alarmId],
      );
      expect(beforeDelete.length, 1);

      await db.delete(DbTables.alarms, where: 'id = ?', whereArgs: [alarmId]);

      final afterDelete = await db.query(
        DbTables.alarmChallenges,
        where: 'alarm_id = ?',
        whereArgs: [alarmId],
      );
      expect(afterDelete, isEmpty);

      // Invalid hour > 23 rejected by CHECK constraint
      await expectLater(
        () => db.insert(DbTables.alarms, {
          'label': 'Invalid',
          'hour': 25,
          'minute': 0,
          'created_at': now,
          'updated_at': now,
        }),
        throwsA(isA<DatabaseException>()),
      );
    });

    test('cascades qr_targets and photo_targets and enforces unique sequence_order',
        () async {
      final now = DateTime.now().toIso8601String();
      final alarmId = await db.insert(DbTables.alarms, {
        'label': 'Relasi Lengkap',
        'hour': 6,
        'minute': 0,
        'created_at': now,
        'updated_at': now,
      });

      await db.insert(DbTables.qrTargets, {
        'alarm_id': alarmId,
        'qr_value': 'WAKEQUEST-BATHROOM-01',
        'label': 'QR Kamar Mandi',
        'created_at': now,
      });

      await db.insert(DbTables.photoTargets, {
        'alarm_id': alarmId,
        'target_label': 'Toothbrush',
        'confidence_threshold': 0.7,
        'model_key': 'mlkit_default',
        'created_at': now,
      });

      final mathId = (await db.query(
        DbTables.challenges,
        where: 'code = ?',
        whereArgs: ['MATH'],
      ))
          .first['id'] as int;

      await db.insert(DbTables.alarmChallenges, {
        'alarm_id': alarmId,
        'challenge_id': mathId,
        'difficulty': 'EASY',
        'sequence_order': 1,
        'created_at': now,
      });

      // Duplicate sequence_order for the same alarm must fail UNIQUE constraint
      await expectLater(
        () => db.insert(DbTables.alarmChallenges, {
          'alarm_id': alarmId,
          'challenge_id': mathId,
          'difficulty': 'HARD',
          'sequence_order': 1,
          'created_at': now,
        }),
        throwsA(isA<DatabaseException>()),
      );

      // Deleting parent alarm cascades qr_targets and photo_targets
      await db.delete(DbTables.alarms, where: 'id = ?', whereArgs: [alarmId]);
      expect(await db.query(DbTables.qrTargets), isEmpty);
      expect(await db.query(DbTables.photoTargets), isEmpty);
    });
  });
}
