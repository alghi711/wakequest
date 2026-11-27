import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/database_migrations.dart';
import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/models/qr_photo_targets.dart';

void main() {
  sqfliteFfiInit();

  test('migrates SQLite schema v6 -> v7 adding QR/Photo metadata columns and registered_qr_library',
      () async {
    final db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 6,
        onConfigure: DatabaseMigrations.onConfigure,
        onCreate: (db, version) async {
          await DatabaseMigrations.onUpgrade(db, 0, 6);
        },
      ),
    );

    await DatabaseMigrations.onUpgrade(db, 6, DatabaseMigrations.currentVersion);

    final qrCols = (await db.rawQuery('PRAGMA table_info(${DbTables.qrTargets})'))
        .map((r) => r['name'] as String)
        .toSet();
    expect(qrCols, containsAll(['location_hint', 'is_active', 'updated_at']));

    final photoCols =
        (await db.rawQuery('PRAGMA table_info(${DbTables.photoTargets})'))
            .map((r) => r['name'] as String)
            .toSet();
    expect(
      photoCols,
      containsAll([
        'display_name',
        'fallback_challenge_code',
        'is_active',
        'updated_at',
      ]),
    );

    final now = DateTime(2026, 11, 27, 6, 0);
    final alarmId = await db.insert(DbTables.alarms, {
      'label': 'Alarm QR',
      'hour': 6,
      'minute': 0,
      'created_at': now.toIso8601String(),
      'updated_at': now.toIso8601String(),
    });

    final qrRecord = QrTargetRecord(
      alarmId: alarmId,
      qrValue: 'WAKEQUEST-BATH-01',
      label: 'Kamar Mandi',
      locationHint: 'Cermin wastafel',
      createdAt: now,
    );
    await db.insert(DbTables.qrTargets, qrRecord.toDbMap());

    final photoRecord = PhotoTargetRecord(
      alarmId: alarmId,
      targetLabel: 'toothbrush',
      displayName: 'Sikat Gigi',
      confidenceThreshold: 0.70,
      createdAt: now,
    );
    await db.insert(DbTables.photoTargets, photoRecord.toDbMap());

    final libEntry = RegisteredQrEntry(
      label: 'QR Dapur',
      qrValue: 'WAKEQUEST-KITCHEN-01',
      locationHint: 'Dispenser',
      createdAt: now,
      updatedAt: now,
    );
    await db.insert(DbTables.registeredQrLibrary, libEntry.toDbMap());

    // Deleting parent alarm cascades qr_targets and photo_targets, preserving library
    await db.delete(DbTables.alarms, where: 'id = ?', whereArgs: [alarmId]);
    expect(await db.query(DbTables.qrTargets), isEmpty);
    expect(await db.query(DbTables.photoTargets), isEmpty);
    expect(await db.query(DbTables.registeredQrLibrary), hasLength(1));

    await db.close();
  });
}
