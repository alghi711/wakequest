import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wakequest/core/services/gentle_wake_volume_service.dart';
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
        case 'setGentleWakePaused':
          return true;
        case 'getGentleWakeStatus':
          return <String, Object?>{
            'active': true,
            'gentleWakeEnabled': true,
            'currentVolumePercent': 45,
            'startVolumePercent': 20,
            'maxSafeVolumePercent': 75,
            'paused': false,
          };
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('GentleWakeRampPlan enforces global safe volume limit ceiling', () {
    final plan = GentleWakeRampPlan.create(
      gentleWakeEnabled: true,
      requestedStartPercent: 20,
      requestedMaxPercent: 100,
      globalSafeLimitPercent: 75,
      rampDurationSeconds: 30,
      stepIntervalSeconds: 5,
    );

    expect(plan.startPercent, 20);
    expect(plan.safeCeilingPercent, 75);
    expect(plan.steps.first, 20);
    expect(plan.steps.last, 75);
    for (var i = 1; i < plan.steps.length; i++) {
      expect(plan.steps[i], greaterThanOrEqualTo(plan.steps[i - 1]));
      expect(plan.steps[i], lessThanOrEqualTo(75));
    }
    expect(plan.volumeAtElapsed(Duration.zero), 20);
    expect(plan.volumeAtElapsed(const Duration(seconds: 15)), inInclusiveRange(45, 50));
    expect(plan.volumeAtElapsed(const Duration(seconds: 90)), 75);
  });

  test('GentleWakeRampPlan jumps straight to safe ceiling when gentle wake disabled', () {
    final plan = GentleWakeRampPlan.create(
      gentleWakeEnabled: false,
      requestedStartPercent: 15,
      requestedMaxPercent: 95,
      globalSafeLimitPercent: 80,
    );

    expect(plan.startPercent, 80);
    expect(plan.safeCeilingPercent, 80);
    expect(plan.steps, [80]);
    expect(plan.volumeAtElapsed(Duration.zero), 80);
  });

  test('GentleWakeVolumeController steps safely, pauses/resumes, and syncs native channel',
      () async {
    final plan = GentleWakeRampPlan.create(
      gentleWakeEnabled: true,
      requestedStartPercent: 20,
      requestedMaxPercent: 60,
      globalSafeLimitPercent: 85,
      rampDurationSeconds: 12,
      stepIntervalSeconds: 4,
    );

    final controller = GentleWakeVolumeController(plan: plan);
    controller.start();
    expect(controller.currentVolumePercent, 20);
    expect(controller.reachedSafeCeiling, isFalse);

    final next = controller.stepForward();
    expect(next, greaterThan(20));

    await controller.pause();
    expect(controller.isPaused, isTrue);
    final whilePaused = controller.stepForward();
    expect(whilePaused, next);

    await controller.resume();
    expect(controller.isPaused, isFalse);

    while (!controller.reachedSafeCeiling) {
      controller.stepForward();
    }
    expect(controller.currentVolumePercent, 60);
    expect(controller.progress, 1.0);

    final status = await controller.fetchNativeStatus();
    expect(status, isNotNull);
    expect(status!.currentVolumePercent, 45);
    expect(status.maxSafeVolumePercent, 75);

    expect(
      calls.where((c) => c.method == 'setGentleWakePaused').length,
      2,
    );

    controller.stop();
    controller.dispose();
  });
}
