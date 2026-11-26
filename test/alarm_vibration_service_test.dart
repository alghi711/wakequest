import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wakequest/core/services/alarm_vibration_service.dart';
import 'package:wakequest/core/services/native_alarm_scheduler.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = NativeAlarmScheduler.defaultChannel;
  late List<MethodCall> calls;
  late bool vibrating;
  late String currentPattern;

  setUp(() {
    calls = <MethodCall>[];
    vibrating = false;
    currentPattern = 'OFF';

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'startAlarmVibration':
          final args = call.arguments as Map;
          final pattern = args['pattern'] as String;
          final repeat = args['repeat'] as bool;
          currentPattern = pattern;
          vibrating = repeat;
          return true;
        case 'stopAlarmVibration':
          vibrating = false;
          currentPattern = 'OFF';
          return true;
        case 'getVibrationStatus':
          return <String, Object?>{
            'isVibrating': vibrating,
            'pattern': currentPattern,
          };
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('resolves known vibration patterns and falls back to STANDARD', () {
    expect(AlarmVibrationPatternSpec.resolve('heartbeat').code, 'HEARTBEAT');
    expect(AlarmVibrationPatternSpec.resolve('STRONG').timingsMs, [0, 800, 300]);
    expect(AlarmVibrationPatternSpec.resolve('OFF').isOff, isTrue);
    expect(AlarmVibrationPatternSpec.resolve('UNKNOWN_X').code, 'STANDARD');
  });

  test('starts repeating vibration and cleanly stops it', () async {
    const service = AlarmVibrationService();

    final started = await service.startVibration('HEARTBEAT');
    expect(started, isTrue);
    var status = await service.getStatus();
    expect(status.isVibrating, isTrue);
    expect(status.patternCode, 'HEARTBEAT');

    final stopped = await service.stopVibration();
    expect(stopped, isTrue);
    status = await service.getStatus();
    expect(status.isVibrating, isFalse);
    expect(status.patternCode, 'OFF');
  });

  test('OFF pattern triggers stop rather than starting vibration', () async {
    const service = AlarmVibrationService();

    final started = await service.startVibration('OFF');
    expect(started, isFalse);
    expect(
      calls.where((c) => c.method == 'startAlarmVibration'),
      isEmpty,
    );
    expect(
      calls.where((c) => c.method == 'stopAlarmVibration'),
      hasLength(1),
    );
  });

  test('previewPattern sends non-repeating flag', () async {
    const service = AlarmVibrationService();

    final ok = await service.previewPattern('PULSE');
    expect(ok, isTrue);
    final call = calls.firstWhere((c) => c.method == 'startAlarmVibration');
    expect((call.arguments as Map)['pattern'], 'PULSE');
    expect((call.arguments as Map)['repeat'], isFalse);
  });
}
