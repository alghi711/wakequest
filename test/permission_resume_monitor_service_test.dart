import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/permission_guide_state.dart';
import 'package:wakequest/core/services/android_permission_platform_service.dart';
import 'package:wakequest/core/services/permission_resume_monitor_service.dart';
import 'package:wakequest/core/services/preferences_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  const channel = AndroidPermissionPlatformService.defaultChannel;

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test(
      'PermissionResumeMonitorService detects granted & revoked transitions on resume and persists SQLite audit',
      () async {
    final tmpDir = await Directory.systemTemp.createTemp('wq_perm_resume_');
    addTearDown(() async {
      if (await tmpDir.exists()) {
        await tmpDir.delete(recursive: true);
      }
    });

    var currentMap = <String, Object?>{
      'notifications': true,
      'exactAlarm': false,
      'fullScreenIntent': true,
      'batteryOptimization': false,
      'camera': false,
      'audioStorage': false,
      'sdkInt': 34,
      'manufacturer': 'Google',
      'brand': 'Pixel',
      'isPowerSaveMode': false,
    };

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'checkDetailedPermissions' ||
          call.method == 'checkPermissions') {
        return currentMap;
      }
      return null;
    });

    final db = WakeQuestDatabase(customPath: '${tmpDir.path}/resume.db');
    final prefs = PreferencesService(database: db);
    await prefs.load();

    var exactAlarmReschedules = 0;
    final recordedDiffs = <PermissionChangeDiff>[];

    final monitor = PermissionResumeMonitorService(
      platformService: const AndroidPermissionPlatformService(),
      database: db,
      preferencesService: prefs,
      onExactAlarmNewlyGranted: () async {
        exactAlarmReschedules++;
      },
      onPermissionDiff: recordedDiffs.add,
    );

    // 1. Initial audit baseline
    final baseline = await monitor.checkNow();
    expect(baseline.hasChanges, isFalse);
    expect(prefs.current.lastPermissionAuditAt, isNotNull);

    // 2. Simulate user enabling Exact Alarm & Battery Optimization, then resuming app
    currentMap = <String, Object?>{
      ...currentMap,
      'exactAlarm': true,
      'batteryOptimization': true,
    };
    monitor.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await Future<void>.delayed(const Duration(milliseconds: 80));

    expect(recordedDiffs.last.newlyGranted, containsAll(<String>[
      PermissionGuideStateRecord.exactAlarm,
      PermissionGuideStateRecord.batteryOptimization,
    ]));
    expect(recordedDiffs.last.exactAlarmNewlyGranted, isTrue);
    expect(exactAlarmReschedules, 1);

    final persistedAfterGrant = await monitor.readPersistedStates();
    final exactRow = persistedAfterGrant.firstWhere(
      (r) => r.permissionKey == PermissionGuideStateRecord.exactAlarm,
    );
    expect(exactRow.isGranted, isTrue);
    expect(exactRow.lastGrantedAt, isNotNull);

    // 3. Simulate user revoking Notifications, then resuming
    currentMap = <String, Object?>{
      ...currentMap,
      'notifications': false,
    };
    final revokeDiff = await monitor.checkNow();
    expect(revokeDiff.newlyRevoked, contains(PermissionGuideStateRecord.notifications));
    expect(revokeDiff.criticalRevoked, isTrue);

    final persistedAfterRevoke = await monitor.readPersistedStates();
    final notifRow = persistedAfterRevoke.firstWhere(
      (r) => r.permissionKey == PermissionGuideStateRecord.notifications,
    );
    expect(notifRow.isGranted, isFalse);
    expect(notifRow.lastDeniedAt, isNotNull);

    monitor.dispose();
    await db.close();
  });
}
