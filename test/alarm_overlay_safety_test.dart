import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wakequest/core/services/alarm_overlay_safety_service.dart';
import 'package:wakequest/core/services/native_alarm_scheduler.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = NativeAlarmScheduler.defaultChannel;
  late List<MethodCall> calls;

  setUp(() {
    calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'getOverlaySafetyPolicy':
          return <String, Object?>{
            'usesSystemAlertWindow': false,
            'usesLockTaskMode': false,
            'blocksHardwareEmergencyKeys': false,
            'blocksSystemNavigation': false,
            'usesFullScreenActivityOnly': true,
            'emergencyStopAlwaysVisible': true,
          };
        case 'releaseAlarmWindowFlags':
          return true;
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('AndroidManifest.xml declares no intrusive overlay or kiosk permissions',
      () {
    final manifestFile = File('android/app/src/main/AndroidManifest.xml');
    expect(manifestFile.existsSync(), isTrue);
    final audit = AlarmOverlaySafetyService.auditManifestXml(
      manifestFile.readAsStringSync(),
    );
    expect(audit.passed, isTrue, reason: audit.violations.join('; '));
  });

  test('MainActivity.kt never uses SYSTEM_ALERT_WINDOW, LockTask, or key blocking',
      () {
    final mainActivity = File(
      'android/app/src/main/kotlin/com/wakequest/wakequest/MainActivity.kt',
    );
    expect(mainActivity.existsSync(), isTrue);
    final audit = AlarmOverlaySafetyService.auditNativeSource(
      mainActivity.readAsStringSync(),
    );
    expect(audit.passed, isTrue, reason: audit.violations.join('; '));
  });

  test('auditRuntimePolicy confirms non-blocking compliance and releases window flags',
      () async {
    const service = AlarmOverlaySafetyService();
    final policy = await service.auditRuntimePolicy();
    expect(policy.isCompliant, isTrue);
    expect(policy.usesSystemAlertWindow, isFalse);
    expect(policy.usesLockTaskMode, isFalse);
    expect(policy.blocksHardwareEmergencyKeys, isFalse);
    expect(policy.emergencyStopAlwaysVisible, isTrue);

    final released = await service.releaseAlarmWindowFlags();
    expect(released, isTrue);
    expect(calls.map((c) => c.method), contains('releaseAlarmWindowFlags'));
  });
}
