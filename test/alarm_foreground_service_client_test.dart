import 'package:flutter_test/flutter_test.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/services/alarm_foreground_service_client.dart';
import 'package:wakequest/core/services/native_alarm_scheduler.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AlarmForegroundServiceClient', () {
    const channel = NativeAlarmScheduler.defaultChannel;
    var running = false;
    var wakeLockHeld = false;
    int? activeAlarmId;
    String? activeLabel;
    int? startedAtMillis;
    bool? lastStopEmergency;

    setUp(() {
      running = false;
      wakeLockHeld = false;
      activeAlarmId = null;
      activeLabel = null;
      startedAtMillis = null;
      lastStopEmergency = null;

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        switch (call.method) {
          case 'startAlarmForegroundService':
            final args = call.arguments as Map;
            running = true;
            wakeLockHeld = true;
            activeAlarmId = args['alarmId'] as int;
            activeLabel = args['label'] as String;
            startedAtMillis = DateTime(2026, 11, 26, 5, 30).millisecondsSinceEpoch;
            return true;
          case 'getAlarmForegroundStatus':
            return <String, Object?>{
              'isRunning': running,
              'activeAlarmId': activeAlarmId,
              'activeLabel': activeLabel,
              'wakeLockHeld': wakeLockHeld,
              'startedAtMillis': startedAtMillis,
            };
          case 'stopActiveAlarm':
            final args = call.arguments as Map;
            lastStopEmergency = args['emergency'] as bool?;
            running = false;
            wakeLockHeld = false;
            activeAlarmId = null;
            activeLabel = null;
            startedAtMillis = null;
            return true;
          default:
            return null;
        }
      });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('starts foreground service with WakeLock, reports status, and releases cleanly on stop',
        () async {
      const client = AlarmForegroundServiceClient();
      final now = DateTime(2026, 11, 26, 5, 30);
      final alarm = Alarm(
        id: 21,
        label: 'Bangun Subuh',
        hour: 5,
        minute: 30,
        createdAt: now,
        updatedAt: now,
      );

      expect(await client.startForegroundAlarm(alarm), isTrue);

      final activeStatus = await client.fetchStatus();
      expect(activeStatus.isRunning, isTrue);
      expect(activeStatus.wakeLockHeld, isTrue);
      expect(activeStatus.activeAlarmId, 21);
      expect(activeStatus.activeLabel, 'Bangun Subuh');
      expect(activeStatus.startedAt, now);

      expect(
        await client.stopForegroundAlarm(21, emergency: true),
        isTrue,
      );
      expect(lastStopEmergency, isTrue);

      final stoppedStatus = await client.fetchStatus();
      expect(stoppedStatus.isRunning, isFalse);
      expect(stoppedStatus.wakeLockHeld, isFalse);
    });
  });
}
