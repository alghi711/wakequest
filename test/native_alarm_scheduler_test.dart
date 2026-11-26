import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/native_alarm_scheduler.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
  });

  group('NativeAlarmScheduler MethodChannel & cancellation on disable', () {
    const channel = NativeAlarmScheduler.defaultChannel;
    late List<MethodCall> calls;
    late bool mockExactAllowed;

    setUp(() {
      calls = <MethodCall>[];
      mockExactAllowed = true;

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        calls.add(call);
        if (call.method == 'scheduleAlarm') {
          return <String, Object?>{
            'scheduled': true,
            'exact': mockExactAllowed,
            'triggerAtMillis':
                (call.arguments as Map)['triggerAtMillis'],
            'fallbackReason': mockExactAllowed
                ? null
                : 'EXACT_ALARM_PERMISSION_DENIED',
          };
        }
        if (call.method == 'cancelAlarm') {
          return true;
        }
        if (call.method == 'stopActiveAlarm') {
          return true;
        }
        if (call.method == 'canScheduleExactAlarms') {
          return mockExactAllowed;
        }
        return null;
      });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test(
        'disabling an alarm via SqliteAlarmRepository cancels AlarmManager schedule',
        () async {
      final ref = DateTime(2026, 11, 26, 6, 0);
      final scheduler = NativeAlarmScheduler(nowProvider: () => ref);
      final wakeDb = WakeQuestDatabase(
        factory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      final repo = SqliteAlarmRepository(
        database: wakeDb,
        scheduler: scheduler,
      );
      await repo.initialize();

      final alarm = await repo.createAlarmAsync(
        Alarm(
          id: 0,
          label: 'Bangun Pagi',
          hour: 6,
          minute: 30,
          enabled: true,
          createdAt: ref,
          updatedAt: ref,
        ),
      );

      expect(calls.length, 1);
      expect(calls.last.method, 'scheduleAlarm');
      expect((calls.last.arguments as Map)['alarmId'], alarm.id);

      // Disable alarm -> must invoke cancelAlarm on native AlarmManager
      await repo.toggleAlarmAsync(alarm.id, false);
      expect(calls.length, 2);
      expect(calls.last.method, 'cancelAlarm');
      expect((calls.last.arguments as Map)['alarmId'], alarm.id);

      await wakeDb.close();
    });

    test('reports fallback honestly when exact alarm permission is denied',
        () async {
      mockExactAllowed = false;
      final ref = DateTime(2026, 11, 26, 6, 0);
      final scheduler = NativeAlarmScheduler(nowProvider: () => ref);

      final result = await scheduler.scheduleAlarm(
        Alarm(
          id: 7,
          label: 'Meeting',
          hour: 7,
          minute: 0,
          enabled: true,
          createdAt: ref,
          updatedAt: ref,
        ),
      );

      expect(result.scheduled, isTrue);
      expect(result.exact, isFalse);
      expect(result.fallbackReason, 'EXACT_ALARM_PERMISSION_DENIED');

      // Scheduling a disabled alarm forces cancelAlarm
      final disabledResult = await scheduler.scheduleAlarm(
        Alarm(
          id: 7,
          label: 'Meeting',
          hour: 7,
          minute: 0,
          enabled: false,
          createdAt: ref,
          updatedAt: ref,
        ),
      );
      expect(disabledResult.scheduled, isFalse);
      expect(calls.last.method, 'cancelAlarm');
    });

    test('passes full alarm audio/vibration/repeat payload and supports emergency stop',
        () async {
      final ref = DateTime(2026, 11, 26, 6, 0);
      final scheduler = NativeAlarmScheduler(nowProvider: () => ref);

      await scheduler.scheduleAlarm(
        Alarm(
          id: 11,
          label: 'Olahraga',
          hour: 6,
          minute: 30,
          daysOfWeek: const [1, 3, 5],
          repeatEnabled: true,
          enabled: true,
          soundSource: 'BUNDLED',
          soundUri: 'classic_bell',
          vibrationPattern: 'STRONG',
          gentleWakeEnabled: true,
          volumeStart: 15,
          volumeMax: 85,
          createdAt: ref,
          updatedAt: ref,
        ),
      );

      final args = calls.last.arguments as Map;
      expect(args['soundUri'], 'classic_bell');
      expect(args['vibrationPattern'], 'STRONG');
      expect(args['daysOfWeek'], [1, 3, 5]);
      expect(args['volumeMax'], 85);

      final stopped = await scheduler.stopActiveAlarm(11, emergency: true);
      expect(stopped, isTrue);
      expect(calls.last.method, 'stopActiveAlarm');
      expect((calls.last.arguments as Map)['emergency'], isTrue);
    });
  });
}
