import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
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
        if (call.method == 'stopActiveAlarm') return true;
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

      // Cancel quick alarm deletes row, cancels AlarmManager, and stops active ringing
      final cancelOutcome = await service.cancelQuickAlarmDetailed(
        outcome.record.alarm.id,
      );
      expect(cancelOutcome.cancelled, isTrue);
      expect(cancelOutcome.cancelledAlarm?.id, outcome.record.alarm.id);
      expect(cancelOutcome.stoppedActiveRinging, isTrue);
      expect(
        calls.any((c) => c.method == 'cancelAlarm'),
        isTrue,
      );
      expect(
        calls.any((c) => c.method == 'stopActiveAlarm'),
        isTrue,
      );
      expect(await alarmRepo.fetchAlarmById(outcome.record.alarm.id), isNull);

      await wakeDb.close();
    });

    test(
        'cancelQuickAlarmDetailed guards regular alarms and reports NOT_FOUND cleanly',
        () async {
      final now = DateTime(2026, 11, 26, 14, 10, 0);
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

      final regular = await alarmRepo.createAlarmAsync(
        Alarm(
          id: 0,
          label: 'Alarm Kerja',
          hour: 6,
          minute: 30,
          daysOfWeek: const [1, 2, 3, 4, 5],
          repeatEnabled: true,
          enabled: true,
          quickAlarm: false,
          createdAt: now,
          updatedAt: now,
        ),
      );

      final service = QuickAlarmSchedulerService(
        repository: QuickAlarmRepository(alarmRepository: alarmRepo),
        scheduler: scheduler,
      );

      calls.clear();
      final regularOutcome = await service.cancelQuickAlarmDetailed(regular.id);
      expect(regularOutcome.cancelled, isFalse);
      expect(regularOutcome.reason, 'NOT_A_QUICK_ALARM');
      expect(calls, isEmpty);
      expect(await alarmRepo.fetchAlarmById(regular.id), isNotNull);

      final missingOutcome = await service.cancelQuickAlarmDetailed(9999);
      expect(missingOutcome.cancelled, isFalse);
      expect(missingOutcome.reason, 'NOT_FOUND');

      await wakeDb.close();
    });

    test(
        'cancelAllQuickAlarms removes only quick alarms and supports undo restore',
        () async {
      final now = DateTime(2026, 11, 26, 15, 0, 0);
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

      final regular = await alarmRepo.createAlarmAsync(
        Alarm(
          id: 0,
          label: 'Bangun Subuh',
          hour: 4,
          minute: 45,
          daysOfWeek: const [1, 2, 3, 4, 5, 6, 7],
          repeatEnabled: true,
          enabled: true,
          quickAlarm: false,
          createdAt: now,
          updatedAt: now,
        ),
      );

      final service = QuickAlarmSchedulerService(
        repository: QuickAlarmRepository(alarmRepository: alarmRepo),
        scheduler: scheduler,
      );

      final first = await service.scheduleQuickAlarm(
        const QuickAlarmDraft(durationMinutes: 10, label: 'Rebus Telur'),
        reference: now,
      );
      await service.scheduleQuickAlarm(
        const QuickAlarmDraft(durationMinutes: 30, label: 'Istirahat'),
        reference: now,
      );

      final bulkCancel = await service.cancelAllQuickAlarms();
      expect(bulkCancel.cancelledCount, 2);
      expect(await service.repository.fetchAllQuickAlarms(), isEmpty);
      expect(await alarmRepo.fetchAlarmById(regular.id), isNotNull);

      // Restore while still in the future succeeds and re-schedules at exact targetTime
      final restored = await service.restoreCancelledQuickAlarm(
        first.record,
        reference: now.add(const Duration(minutes: 2)),
      );
      expect(restored, isNotNull);
      expect(restored!.scheduleResult.scheduled, isTrue);
      expect(restored.record.targetTime, first.record.targetTime);
      expect(await alarmRepo.fetchAlarmById(first.record.alarm.id), isNotNull);

      // Restore after targetTime has passed returns null without scheduling
      final expiredRestore = await service.restoreCancelledQuickAlarm(
        first.record,
        reference: now.add(const Duration(minutes: 15)),
      );
      expect(expiredRestore, isNull);

      await wakeDb.close();
    });
  });
}
