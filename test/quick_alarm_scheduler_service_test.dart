import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/quick_alarm_request.dart';
import 'package:wakequest/core/repositories/quick_alarm_repository.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/native_alarm_scheduler.dart';
import 'package:wakequest/core/services/quick_alarm_scheduler_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
  });

  group('QuickAlarmSchedulerService with AlarmManager MethodChannel', () {
    const channel = NativeAlarmScheduler.defaultChannel;
    late List<MethodCall> calls;
    late bool exactAllowed;

    setUp(() {
      calls = <MethodCall>[];
      exactAllowed = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        if (call.method == 'scheduleAlarm') {
          return <String, Object?>{
            'scheduled': true,
            'exact': exactAllowed,
            'triggerAtMillis': (call.arguments as Map)['triggerAtMillis'],
            'fallbackReason':
                exactAllowed ? null : 'EXACT_ALARM_PERMISSION_DENIED',
          };
        }
        if (call.method == 'cancelAlarm') return true;
        return null;
      });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('schedules quick alarm at exact duration timestamp and cancels cleanly',
        () async {
      final now = DateTime(2026, 11, 26, 14, 10, 25);
      final wakeDb = WakeQuestDatabase(
        factory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      final scheduler = NativeAlarmScheduler(nowProvider: () => now);
      final alarmRepo = SqliteAlarmRepository(
        database: wakeDb,
        scheduler: scheduler,
      );
      await alarmRepo.initialize();

      final service = QuickAlarmSchedulerService(
        repository: QuickAlarmRepository(alarmRepository: alarmRepo),
        scheduler: scheduler,
      );

      final outcome = await service.scheduleQuickAlarm(
        const QuickAlarmDraft(durationMinutes: 20, label: 'Power Nap'),
        reference: now,
      );

      final expectedTarget = DateTime(2026, 11, 26, 14, 30, 25);
      expect(outcome.record.targetTime, expectedTarget);
      expect(outcome.scheduleResult.scheduled, isTrue);
      expect(outcome.scheduleResult.exact, isTrue);
      expect(outcome.fallbackAdvisory, isNull);

      final lastSchedule =
          calls.lastWhere((c) => c.method == 'scheduleAlarm');
      final args = lastSchedule.arguments as Map;
      expect(args['quickAlarm'], isTrue);
      expect(args['triggerAtMillis'], expectedTarget.millisecondsSinceEpoch);

      // Cancel quick alarm deletes row & invokes native cancelAlarm
      expect(await service.cancelQuickAlarm(outcome.record.alarm.id), isTrue);
      expect(calls.last.method, 'cancelAlarm');

      await wakeDb.close();
    });
  });
}
