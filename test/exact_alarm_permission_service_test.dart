import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';
import 'package:wakequest/core/services/exact_alarm_permission_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ExactAlarmPermissionService & NativePermissionRepository', () {
    const channel = ExactAlarmPermissionService.defaultChannel;
    late Map<String, bool> mockStates;
    late List<MethodCall> calls;

    setUp(() {
      calls = <MethodCall>[];
      mockStates = {
        'exactAlarm': false,
        'notifications': true,
        'fullScreenIntent': false,
        'batteryOptimization': true,
      };

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        calls.add(call);
        if (call.method == 'checkPermissions') {
          return Map<String, bool>.from(mockStates);
        }
        if (call.method == 'openPermissionSettings') {
          final type = (call.arguments as Map)['type'] as String;
          mockStates[type] = true;
          return true;
        }
        if (call.method == 'requestNotificationPermission') {
          mockStates['notifications'] = true;
          return true;
        }
        return null;
      });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('reports exact alarm denied fallback honestly and opens settings',
        () async {
      const service = ExactAlarmPermissionService();
      final snapshot = await service.checkPermissions();

      expect(snapshot.exactAlarm, isFalse);
      expect(snapshot.fallbackModeActive, isTrue);
      expect(snapshot.exactAlarmSummary, contains('fallback'));
      expect(await service.isExactAlarmGranted(), isFalse);

      final opened = await service.openExactAlarmSettings();
      expect(opened, isTrue);
      expect(calls.last.method, 'openPermissionSettings');
      expect((calls.last.arguments as Map)['type'], 'exactAlarm');

      expect(await service.isExactAlarmGranted(), isTrue);
    });

    test('NativePermissionRepository refreshes and updates missing permissions',
        () async {
      final repo = NativePermissionRepository(
        service: const ExactAlarmPermissionService(),
      );
      await repo.refresh();

      expect(repo.isGranted(AppPermissionType.exactAlarm), isFalse);
      expect(repo.isGranted(AppPermissionType.notifications), isTrue);
      expect(repo.allCriticalGranted, isFalse);

      mockStates['exactAlarm'] = true;
      mockStates['fullScreenIntent'] = true;
      await repo.refresh();

      expect(repo.allCriticalGranted, isTrue);
      expect(repo.allGranted, isTrue);
    });

    test('evaluates scheduling advisories and requests runtime notification permission',
        () async {
      mockStates['notifications'] = false;
      const service = ExactAlarmPermissionService();

      final before = await service.checkPermissions();
      final advisories = before.evaluateBeforeScheduling();
      expect(
        advisories.map((a) => a.type).toSet(),
        {
          AppPermissionType.exactAlarm,
          AppPermissionType.notifications,
          AppPermissionType.fullScreenIntent,
        },
      );

      final granted = await service.requestNotificationPermission();
      expect(granted, isTrue);
      expect(calls.last.method, 'requestNotificationPermission');
    });
  });
}
