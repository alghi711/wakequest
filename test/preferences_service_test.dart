import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/services/preferences_service.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('PreferencesService persists defaults, clamps inputs, notifies listeners, and reloads from SQLite',
      () async {
    final tmpDir = await Directory.systemTemp.createTemp('wq_prefs_svc_');
    addTearDown(() async {
      if (await tmpDir.exists()) {
        await tmpDir.delete(recursive: true);
      }
    });

    final dbPath = '${tmpDir.path}/prefs.db';
    final db = WakeQuestDatabase(customPath: dbPath);
    final service = PreferencesService(database: db);

    var notifications = 0;
    service.addListener(() => notifications++);

    final initial = await service.load();
    expect(service.initialized, isTrue);
    expect(initial.defaultSnoozeMinutes, 5);
    expect(initial.maxSnoozeCount, 3);
    expect(initial.safeVolumeLimit, 80);
    expect(initial.themeMode, 'LIGHT');
    expect(notifications, 1);

    // Clamping + theme normalization
    await service.setSnoozeDefaults(defaultSnoozeMinutes: 99, maxSnoozeCount: -2);
    expect(service.current.defaultSnoozeMinutes, 60);
    expect(service.current.maxSnoozeCount, 0);

    await service.setVolumeDefaults(gentleWakeEnabled: false, safeVolumeLimit: 10);
    expect(service.current.gentleWakeEnabled, isFalse);
    expect(service.current.safeVolumeLimit, 20);

    await service.setThemeMode('dark');
    expect(service.current.themeMode, 'DARK');

    await service.updatePermissionGuideProgress(step: 4, completed: true);
    expect(service.current.permissionGuideCompleted, isTrue);
    expect(service.current.onboardingCompleted, isTrue);
    expect(service.current.permissionGuideStep, 4);

    // Alarm defaults template reflects current settings
    expect(service.alarmDefaults.snoozeDurationMin, 60);
    expect(service.alarmDefaults.volumeMax, 20);

    // Reload via fresh instance pointing to the same SQLite DB
    final reloadedService = PreferencesService(database: db);
    final persisted = await reloadedService.load();
    expect(persisted.themeMode, 'DARK');
    expect(persisted.defaultSnoozeMinutes, 60);
    expect(persisted.maxSnoozeCount, 0);
    expect(persisted.safeVolumeLimit, 20);
    expect(persisted.permissionGuideCompleted, isTrue);

    // Reset restores factory defaults while keeping permission guide completion
    await reloadedService.resetToDefaults();
    expect(reloadedService.current.defaultSnoozeMinutes, 5);
    expect(reloadedService.current.maxSnoozeCount, 3);
    expect(reloadedService.current.safeVolumeLimit, 80);
    expect(reloadedService.current.themeMode, 'LIGHT');
    expect(reloadedService.current.permissionGuideCompleted, isTrue);

    await db.close();
  });

  test('PreferencesService works in-memory without database for web fallback',
      () async {
    final service = PreferencesService();
    expect(service.isInMemoryOnly, isTrue);

    await service.load();
    await service.setThemeMode('SYSTEM');
    await service.recordPermissionAudit();
    await service.setMediaPermissionAcknowledged(camera: true, audioStorage: true);

    expect(service.current.themeMode, 'SYSTEM');
    expect(service.current.lastPermissionAuditAt, isNotNull);
    expect(service.current.cameraPermissionAcknowledged, isTrue);
    expect(service.current.audioStoragePermissionAcknowledged, isTrue);
  });
}
