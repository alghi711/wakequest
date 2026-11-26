import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/models/quick_alarm_request.dart';
import 'package:wakequest/core/repositories/alarm_repository.dart';
import 'package:wakequest/core/repositories/quick_alarm_repository.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/alarm_scheduler_port.dart';
import 'package:wakequest/core/services/alarm_service.dart';
import 'package:wakequest/core/services/native_alarm_scheduler.dart';
import 'package:wakequest/core/services/quick_alarm_integration_service.dart';
import 'package:wakequest/core/services/quick_alarm_scheduler_service.dart';
import 'package:wakequest/features/alarms/presentation/quick_alarm_page.dart';

class _SpyQuickAlarmSchedulerService extends QuickAlarmSchedulerService {
  _SpyQuickAlarmSchedulerService(this.mockRepo)
      : super(
          repository: QuickAlarmRepository(
            alarmRepository: SqliteAlarmRepository(
              database: WakeQuestDatabase(
                factory: databaseFactoryFfi,
                customPath: inMemoryDatabasePath,
              ),
            ),
          ),
          scheduler: const NoopAlarmScheduler(),
        );

  final MockAlarmRepository mockRepo;
  final List<QuickAlarmDraft> scheduledDrafts = <QuickAlarmDraft>[];
  final List<int> cancelledIds = <int>[];

  @override
  Future<QuickAlarmScheduleOutcome> scheduleQuickAlarm(
    QuickAlarmDraft draft, {
    DateTime? reference,
  }) async {
    scheduledDrafts.add(draft);
    final now = reference ?? DateTime.now();
    final target = now.add(Duration(minutes: draft.durationMinutes));
    final created = mockRepo.addAlarm(draft.toAlarm(now));
    return QuickAlarmScheduleOutcome(
      record: QuickAlarmRecord(alarm: created, targetTime: target),
      scheduleResult: ScheduleResult(
        scheduled: true,
        exact: true,
        triggerAt: target,
      ),
    );
  }

  @override
  Future<QuickAlarmCancelOutcome> cancelQuickAlarmDetailed(
    int alarmId, {
    bool stopIfRinging = true,
  }) async {
    cancelledIds.add(alarmId);
    final existing = mockRepo.getById(alarmId);
    mockRepo.deleteAlarm(alarmId);
    return QuickAlarmCancelOutcome(
      cancelled: existing != null,
      cancelledAlarm: existing,
      stoppedActiveRinging: true,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
  });

  group('QuickAlarmIntegrationService', () {
    const channel = NativeAlarmScheduler.defaultChannel;
    late List<MethodCall> calls;

    setUp(() {
      calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        if (call.method == 'scheduleAlarm') {
          return <String, Object?>{
            'scheduled': true,
            'exact': true,
            'triggerAtMillis': (call.arguments as Map)['triggerAtMillis'],
            'fallbackReason': null,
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

    test(
        'quick alarm shares ring payload, unified next-alarm ordering, alarm_logs, and auto-disables on dismissal',
        () async {
      final now = DateTime(2026, 11, 26, 14, 0, 0);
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

      final quickRepo = QuickAlarmRepository(alarmRepository: alarmRepo);
      final alarmService = AlarmService(
        repository: alarmRepo,
        scheduler: scheduler,
      );
      final quickScheduler = QuickAlarmSchedulerService(
        repository: quickRepo,
        scheduler: scheduler,
      );
      final integration = QuickAlarmIntegrationService(
        alarmRepository: alarmRepo,
        quickAlarmRepository: quickRepo,
        alarmService: alarmService,
        scheduler: scheduler,
      );

      // Create a regular alarm later today (16:00)
      final regularOutcome = await alarmService.saveAlarm(
        Alarm(
          id: 0,
          label: 'Olahraga Sore',
          hour: 16,
          minute: 0,
          daysOfWeek: const [1, 2, 3, 4, 5],
          repeatEnabled: true,
          enabled: true,
          quickAlarm: false,
          createdAt: now,
          updatedAt: now,
        ),
      );

      // Schedule a quick alarm in 15 minutes (14:15)
      final quickOutcome = await quickScheduler.scheduleQuickAlarm(
        const QuickAlarmDraft(
          durationMinutes: 15,
          label: 'Power Nap',
          enableMathChallenge: true,
        ),
        reference: now,
      );

      // Shared ring payload carries challenge + always allows emergency stop
      final payload = integration.buildRingPayload(quickOutcome.record.alarm);
      expect(payload.isQuickAlarm, isTrue);
      expect(payload.emergencyStopAllowed, isTrue);
      expect(payload.challenges.length, 1);
      expect(payload.challenges.first.type, ChallengeType.math);

      // Unified next-alarm picks the sooner quick alarm over the regular alarm
      final nextBefore = await integration.queryUnifiedNextActiveAlarm(now);
      expect(nextBefore?.alarm.id, quickOutcome.record.alarm.id);

      // Dismiss quick alarm -> writes alarm_logs, disables quick alarm, rolls over to regular alarm
      final dismissedAt = DateTime(2026, 11, 26, 14, 15, 20);
      final dismissOutcome = await integration.handleQuickAlarmDismissed(
        quickOutcome.record.alarm.id,
        scheduledAt: quickOutcome.record.targetTime,
        firedAt: quickOutcome.record.targetTime,
        dismissedAt: dismissedAt,
        challengeCompleted: true,
        challengeAttempts: 1,
      );

      expect(dismissOutcome, isNotNull);
      expect(dismissOutcome!.updatedAlarm.enabled, isFalse);
      expect(dismissOutcome.stoppedActiveRinging, isTrue);
      expect(dismissOutcome.nextActiveAlarm?.alarm.id, regularOutcome.alarm.id);

      final db = await wakeDb.open();
      final logs = await db.query(
        DbTables.alarmLogs,
        where: 'id = ?',
        whereArgs: [dismissOutcome.alarmLogId],
      );
      expect(logs.length, 1);
      expect(logs.first['alarm_id'], quickOutcome.record.alarm.id);
      expect(logs.first['challenge_completed'], 1);
      expect(logs.first['final_status'], 'DISMISSED');

      await wakeDb.close();
    });

    test('promotes quick alarm into a repeating regular alarm seamlessly',
        () async {
      final now = DateTime(2026, 11, 26, 7, 0, 0);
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

      final quickRepo = QuickAlarmRepository(alarmRepository: alarmRepo);
      final alarmService = AlarmService(
        repository: alarmRepo,
        scheduler: scheduler,
      );
      final quickScheduler = QuickAlarmSchedulerService(
        repository: quickRepo,
        scheduler: scheduler,
      );
      final integration = QuickAlarmIntegrationService(
        alarmRepository: alarmRepo,
        quickAlarmRepository: quickRepo,
        alarmService: alarmService,
        scheduler: scheduler,
      );

      final quick = await quickScheduler.scheduleQuickAlarm(
        const QuickAlarmDraft(durationMinutes: 45, label: 'Stretch Pagi'),
        reference: now,
      );

      final promoted = await integration.promoteQuickAlarmToRegular(
        quick.record.alarm.id,
        daysOfWeek: const [1, 3, 5],
        repeatEnabled: true,
      );

      expect(promoted, isNotNull);
      expect(promoted!.alarm.quickAlarm, isFalse);
      expect(promoted.alarm.repeatEnabled, isTrue);
      expect(promoted.alarm.daysOfWeek, [1, 3, 5]);
      expect(promoted.alarm.challenges.length, 1);
      expect(await quickRepo.fetchAllQuickAlarms(), isEmpty);

      await wakeDb.close();
    });

    testWidgets(
        'QuickAlarmPage schedules through QuickAlarmSchedulerService cleanly',
        (tester) async {
      final now = DateTime(2026, 11, 26, 10, 0, 0);
      final mockRepo = MockAlarmRepository(initialAlarms: const <Alarm>[]);
      final spyService = _SpyQuickAlarmSchedulerService(mockRepo);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: QuickAlarmPage(
            repository: mockRepo,
            quickAlarmService: spyService,
            initialNow: now,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('quick-alarm-start-button')));
      await tester.pumpAndSettle();

      expect(spyService.scheduledDrafts.length, 1);
      expect(spyService.scheduledDrafts.first.durationMinutes, 30);
      expect(mockRepo.alarms.length, 1);
      expect(mockRepo.alarms.first.quickAlarm, isTrue);
    });
  });
}
