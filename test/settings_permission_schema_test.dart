import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/database_migrations.dart';
import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/app_settings.dart';
import 'package:wakequest/core/models/permission_guide_state.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('migrates SQLite schema v9 -> v10 with permission guide columns and table',
      () async {
    final tmpDir = await Directory.systemTemp.createTemp('wq_v10_mig_');
    addTearDown(() async {
      if (await tmpDir.exists()) {
        await tmpDir.delete(recursive: true);
      }
    });

    final dbPath = '${tmpDir.path}/wakequest_v9_to_v10.db';
    final db = await openDatabase(
      dbPath,
      version: 9,
      onConfigure: DatabaseMigrations.onConfigure,
      onCreate: (db, v) async => DatabaseMigrations.onUpgrade(db, 0, 9),
    );

    // Verify legacy v9 settings exist before upgrading
    final legacySettings = await db.query(DbTables.appSettings, limit: 1);
    expect(legacySettings, hasLength(1));

    // Upgrade to v10
    await DatabaseMigrations.onUpgrade(db, 9, DatabaseMigrations.currentVersion);

    final settingsCols = await db.rawQuery(
      'PRAGMA table_info(${DbTables.appSettings})',
    );
    final colNames = settingsCols.map((r) => r['name'] as String).toSet();
    expect(colNames, contains('permission_guide_completed'));
    expect(colNames, contains('permission_guide_step'));
    expect(colNames, contains('permission_guide_completed_at'));
    expect(colNames, contains('last_permission_audit_at'));
    expect(colNames, contains('camera_permission_acknowledged'));
    expect(colNames, contains('audio_storage_permission_acknowledged'));

    final permRows = await db.query(DbTables.permissionGuideStates);
    expect(permRows, hasLength(6));
    final keys = permRows.map((r) => r['permission_key'] as String).toSet();
    expect(keys, containsAll(PermissionGuideStateRecord.allKeys));

    final criticalCount =
        permRows.where((r) => (r['is_critical'] as int) == 1).length;
    expect(criticalCount, 3);

    await db.close();
  });

  test('fresh WakeQuestDatabase v10 round-trips AppSettings & PermissionGuideStateRecord',
      () async {
    final tmpDir = await Directory.systemTemp.createTemp('wq_v10_fresh_');
    addTearDown(() async {
      if (await tmpDir.exists()) {
        await tmpDir.delete(recursive: true);
      }
    });

    final database = WakeQuestDatabase(
      customPath: '${tmpDir.path}/fresh_v10.db',
    );
    final db = await database.open();

    final rows = await db.query(DbTables.appSettings, limit: 1);
    final loaded = AppSettings.fromDbMap(rows.first);
    expect(loaded.permissionGuideCompleted, isFalse);
    expect(loaded.permissionGuideStep, 0);

    final now = DateTime(2026, 11, 27, 9, 0);
    final updated = loaded.copyWith(
      defaultSnoozeMinutes: 10,
      maxSnoozeCount: 2,
      safeVolumeLimit: 75,
      themeMode: 'DARK',
      permissionGuideCompleted: true,
      permissionGuideStep: 4,
      permissionGuideCompletedAt: now,
      lastPermissionAuditAt: now,
      cameraPermissionAcknowledged: true,
      audioStoragePermissionAcknowledged: true,
      updatedAt: now,
    );
    await db.update(
      DbTables.appSettings,
      updated.toDbMap(),
      where: 'id = ?',
      whereArgs: [loaded.id],
    );

    final reloaded = AppSettings.fromDbMap(
      (await db.query(DbTables.appSettings, limit: 1)).first,
    );
    expect(reloaded.themeMode, 'DARK');
    expect(reloaded.permissionGuideCompleted, isTrue);
    expect(reloaded.permissionGuideStep, 4);
    expect(reloaded.cameraPermissionAcknowledged, isTrue);
    expect(reloaded.audioStoragePermissionAcknowledged, isTrue);

    final permRow = (await db.query(
      DbTables.permissionGuideStates,
      where: 'permission_key = ?',
      whereArgs: [PermissionGuideStateRecord.exactAlarm],
    ))
        .first;
    final rec = PermissionGuideStateRecord.fromDbMap(permRow);
    expect(rec.isCritical, isTrue);
    expect(rec.isGranted, isFalse);

    await database.close();
  });
}
