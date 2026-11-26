import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';
import 'package:wakequest/core/services/exact_alarm_permission_service.dart';
import 'package:wakequest/core/services/full_screen_notification_service.dart';
import 'package:wakequest/core/services/fullscreen_fallback_service.dart';
import 'package:wakequest/core/services/native_alarm_scheduler.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const permChannel = ExactAlarmPermissionService.defaultChannel;
  const alarmChannel = NativeAlarmScheduler.defaultChannel;

  late List<MethodCall> permCalls;
  late List<MethodCall> alarmCalls;
  late bool mockNotificationsGranted;
  late bool mockFullScreenGranted;
  late bool mockTriggerUsedFullScreen;

  setUp(() {
    permCalls = <MethodCall>[];
    alarmCalls = <MethodCall>[];
    mockNotificationsGranted = true;
    mockFullScreenGranted = true;
    mockTriggerUsedFullScreen = true;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(permChannel, (call) async {
      permCalls.add(call);
      switch (call.method) {
        case 'checkPermissions':
          return <String, Object?>{
            'exactAlarm': true,
            'notifications': mockNotificationsGranted,
            'fullScreenIntent': mockFullScreenGranted,
            'batteryOptimization': true,
          };
        case 'openPermissionSettings':
          return true;
      }
      return null;
    });

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(alarmChannel, (call) async {
      alarmCalls.add(call);
      switch (call.method) {
        case 'canUseFullScreenIntent':
          return mockFullScreenGranted;
        case 'triggerFullScreenNotification':
          return <String, Object?>{
            'shown': true,
            'usedFullScreenIntent': mockTriggerUsedFullScreen,
            'emergencyActionAttached': true,
          };
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(permChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(alarmChannel, null);
  });

  final sampleAlarm = Alarm(
    id: 12,
    label: 'Bangun Subuh',
    hour: 5,
    minute: 0,
    createdAt: DateTime(2026, 11, 26, 5, 0),
    updatedAt: DateTime(2026, 11, 26, 5, 0),
  );

  test('uses fullScreenActivity when notifications and full-screen intent are granted',
      () async {
    const service = FullScreenFallbackService();
    final outcome = await service.dispatchWithFallback(sampleAlarm);

    expect(outcome.plan.mode, FullScreenDeliveryMode.fullScreenActivity);
    expect(outcome.plan.canLaunchFullScreen, isTrue);
    expect(outcome.plan.shouldShowFallbackBanner, isFalse);
    expect(outcome.plan.recommendedSettingsAction, isNull);
    expect(outcome.dispatchedViaFallback, isFalse);
    expect(outcome.notificationResult.shown, isTrue);
    expect(outcome.notificationResult.usedFullScreenIntent, isTrue);
    expect(outcome.notificationResult.emergencyActionAttached, isTrue);
  });

  test('falls back to high-priority heads-up notification when full-screen intent is denied',
      () async {
    mockFullScreenGranted = false;
    mockTriggerUsedFullScreen = false;

    const service = FullScreenFallbackService();
    final outcome = await service.dispatchWithFallback(sampleAlarm);

    expect(
      outcome.plan.mode,
      FullScreenDeliveryMode.highPriorityHeadsUpFallback,
    );
    expect(outcome.plan.canLaunchFullScreen, isFalse);
    expect(outcome.plan.shouldShowFallbackBanner, isTrue);
    expect(outcome.plan.emergencyStopViaNotificationAvailable, isTrue);
    expect(
      outcome.plan.recommendedSettingsAction,
      AppPermissionType.fullScreenIntent,
    );
    expect(outcome.dispatchedViaFallback, isTrue);
    expect(outcome.notificationResult.shown, isTrue);
    expect(outcome.notificationResult.emergencyActionAttached, isTrue);

    final opened = await service.openRecommendedPermissionSettings(outcome.plan);
    expect(opened, isTrue);
    expect(
      permCalls.any(
        (c) =>
            c.method == 'openPermissionSettings' &&
            (c.arguments as Map)['type'] == 'fullScreenIntent',
      ),
      isTrue,
    );
  });

  test('switches to inAppOnlyBlockedNotifications when notifications are revoked',
      () async {
    mockNotificationsGranted = false;
    mockFullScreenGranted = false;

    const service = FullScreenFallbackService(
      permissionService: ExactAlarmPermissionService(),
      notificationService: FullScreenNotificationService(),
    );
    final outcome = await service.dispatchWithFallback(sampleAlarm);

    expect(
      outcome.plan.mode,
      FullScreenDeliveryMode.inAppOnlyBlockedNotifications,
    );
    expect(outcome.plan.shouldShowFallbackBanner, isTrue);
    expect(outcome.plan.emergencyStopViaNotificationAvailable, isFalse);
    expect(
      outcome.plan.recommendedSettingsAction,
      AppPermissionType.notifications,
    );
    expect(outcome.dispatchedViaFallback, isTrue);
    expect(outcome.notificationResult.shown, isFalse);
    // Must not attempt native notification trigger when notifications are blocked
    expect(
      alarmCalls.where((c) => c.method == 'triggerFullScreenNotification'),
      isEmpty,
    );

    final opened = await service.openFullScreenPermissionSettings();
    expect(opened, isTrue);
  });
}
