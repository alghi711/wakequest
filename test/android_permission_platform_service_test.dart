import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wakequest/core/services/android_permission_platform_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = AndroidPermissionPlatformService.defaultChannel;

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test(
      'AndroidPermissionPlatformService queries all 6 permissions and invokes runtime/settings calls',
      () async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'checkDetailedPermissions':
          return <String, Object?>{
            'notifications': true,
            'exactAlarm': true,
            'fullScreenIntent': true,
            'batteryOptimization': false,
            'camera': true,
            'audioStorage': true,
            'sdkInt': 34,
            'manufacturer': 'Google',
            'brand': 'Pixel',
            'isPowerSaveMode': true,
          };
        case 'requestNotificationPermission':
        case 'requestCameraPermission':
        case 'requestAudioStoragePermission':
        case 'openPermissionSettings':
        case 'openAppDetailsSettings':
          return true;
        default:
          return null;
      }
    });

    const service = AndroidPermissionPlatformService();
    final snapshot = await service.checkDetailedPermissions();

    expect(snapshot.notifications, isTrue);
    expect(snapshot.exactAlarm, isTrue);
    expect(snapshot.fullScreenIntent, isTrue);
    expect(snapshot.batteryOptimization, isFalse);
    expect(snapshot.camera, isTrue);
    expect(snapshot.audioStorage, isTrue);
    expect(snapshot.allCriticalAlarmGranted, isTrue);
    expect(snapshot.allAlarmGranted, isFalse);
    expect(snapshot.grantedAlarmCount, 3);
    expect(snapshot.sdkInt, 34);
    expect(snapshot.isPowerSaveMode, isTrue);

    final records = snapshot.toStateRecords(DateTime(2026, 11, 27, 9, 0));
    expect(records, hasLength(6));

    expect(await service.requestNotificationPermission(), isTrue);
    expect(await service.requestCameraPermission(), isTrue);
    expect(await service.requestAudioStoragePermission(), isTrue);
    expect(await service.openPermissionSettings('exactAlarm'), isTrue);
    expect(await service.openAppDetailsSettings(), isTrue);

    expect(
      calls.map((c) => c.method).toList(),
      <String>[
        'checkDetailedPermissions',
        'requestNotificationPermission',
        'requestCameraPermission',
        'requestAudioStoragePermission',
        'openPermissionSettings',
        'openAppDetailsSettings',
      ],
    );
  });

  test('AndroidPermissionPlatformService degrades safely on MissingPluginException',
      () async {
    const service = AndroidPermissionPlatformService(
      channel: MethodChannel('com.wakequest.wakequest/unregistered_test_channel'),
    );
    final snapshot = await service.checkDetailedPermissions();
    expect(snapshot.allCriticalAlarmGranted, isFalse);
    expect(await service.requestCameraPermission(), isFalse);
    expect(await service.openPermissionSettings('camera'), isFalse);
  });

  test('Kotlin PermissionChecker, MainActivity, and Manifest declare expected channel & permissions',
      () {
    final checkerSrc = File(
      'android/app/src/main/kotlin/com/wakequest/wakequest/PermissionChecker.kt',
    ).readAsStringSync();
    final activitySrc = File(
      'android/app/src/main/kotlin/com/wakequest/wakequest/MainActivity.kt',
    ).readAsStringSync();
    final manifestSrc =
        File('android/app/src/main/AndroidManifest.xml').readAsStringSync();

    expect(checkerSrc, contains('checkDetailedStatus'));
    expect(checkerSrc, contains('isCameraGranted'));
    expect(checkerSrc, contains('isAudioStorageGranted'));
    expect(activitySrc, contains('"checkDetailedPermissions"'));
    expect(activitySrc, contains('"requestAudioStoragePermission"'));
    expect(activitySrc, contains('"openAppDetailsSettings"'));
    expect(manifestSrc, contains('android.permission.READ_MEDIA_AUDIO'));
    expect(manifestSrc, contains('android.permission.SCHEDULE_EXACT_ALARM'));
    expect(manifestSrc, contains('android.permission.POST_NOTIFICATIONS'));
    expect(manifestSrc, contains('android.permission.USE_FULL_SCREEN_INTENT'));
  });
}
