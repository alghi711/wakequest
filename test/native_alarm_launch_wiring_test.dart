import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/repositories/alarm_repository.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/alarm_scheduler_port.dart';
import 'package:wakequest/core/services/native_alarm_scheduler.dart';
import 'package:wakequest/main.dart';

class _RecordingScheduler implements AlarmSchedulerPort {
  final List<Alarm> scheduled = <Alarm>[];
  final List<int> cancelled = <int>[];

  @override
  Future<ScheduleResult> scheduleAlarm(Alarm alarm) async {
    scheduled.add(alarm);
    return ScheduleResult(
      scheduled: true,
      exact: true,
      triggerAt: DateTime.now().add(const Duration(minutes: 5)),
    );
  }

  @override
  Future<ScheduleResult> scheduleAt(Alarm alarm, DateTime triggerAt) async {
    scheduled.add(alarm);
    return ScheduleResult(scheduled: true, exact: true, triggerAt: triggerAt);
  }

  @override
  Future<void> cancelAlarm(int alarmId) async {
    cancelled.add(alarmId);
  }

  @override
  Future<bool> stopActiveAlarm(int alarmId, {bool emergency = false}) async {
    return true;
  }

  @override
  Future<void> rescheduleAll(List<Alarm> alarms) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  const alarmChannel = NativeAlarmScheduler.defaultChannel;

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(alarmChannel, null);
  });

  test('SqliteAlarmRepository.addAlarm schedules persisted alarm with AlarmSchedulerPort',
      () async {
    final tmpDir = await Directory.systemTemp.createTemp('wq_add_sched_');
    addTearDown(() async {
      if (await tmpDir.exists()) {
        await tmpDir.delete(recursive: true);
      }
    });

    final db = WakeQuestDatabase(customPath: '${tmpDir.path}/sched.db');
    final scheduler = _RecordingScheduler();
    final repo = SqliteAlarmRepository(database: db, scheduler: scheduler);
    await repo.initialize();

    final now = DateTime.now();
    repo.addAlarm(
      Alarm(
        id: 0,
        label: 'Tes Bangun HP',
        hour: 7,
        minute: 30,
        enabled: true,
        challenges: const [
          AlarmChallengeConfig(
            id: 1,
            type: ChallengeType.math,
            difficulty: ChallengeDifficulty.easy,
            sequenceOrder: 1,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      ),
    );
    await repo.flush();

    expect(scheduler.scheduled, hasLength(1));
    expect(scheduler.scheduled.first.id, greaterThan(0));
    expect(scheduler.scheduled.first.label, 'Tes Bangun HP');
    expect(scheduler.scheduled.first.challenges, hasLength(1));

    await db.close();
  });

  testWidgets(
      'WakeQuestApp automatically opens AlarmRingFlowPage on pending native alarm launch and stops native audio on Emergency Stop',
      (tester) async {
    final calls = <MethodCall>[];
    var pendingConsumed = false;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(alarmChannel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'getPendingAlarmLaunch':
          if (!pendingConsumed) {
            pendingConsumed = true;
            return <String, Object?>{
              'alarmId': 42,
              'label': 'Alarm Pagi Asli',
              'fullScreenGranted': true,
            };
          }
          return null;
        case 'getAlarmForegroundStatus':
          return <String, Object?>{'isRunning': false};
        case 'stopActiveAlarm':
        case 'releaseAlarmWindowFlags':
          return true;
        default:
          return null;
      }
    });

    final now = DateTime.now();
    final mockRepo = MockAlarmRepository(
      initialAlarms: [
        Alarm(
          id: 42,
          label: 'Alarm Pagi Asli',
          hour: 6,
          minute: 30,
          enabled: true,
          challenges: const [
            AlarmChallengeConfig(
              id: 2,
              type: ChallengeType.math,
              difficulty: ChallengeDifficulty.easy,
              sequenceOrder: 1,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ],
    );

    await tester.pumpWidget(
      WakeQuestApp(
        alarmRepository: mockRepo,
        permissionRepository: MockPermissionRepository(),
      ),
    );
    await tester.pumpAndSettle();

    // AlarmRingFlowPage should be pushed automatically with alarm label and challenge CTA
    expect(find.text('Alarm Pagi Asli'), findsWidgets);
    expect(find.byKey(const Key('ring-emergency-stop-button')), findsOneWidget);

    // Tap Emergency Stop -> confirm -> native stopActiveAlarm & releaseAlarmWindowFlags invoked
    final emergencyBtn = find.byKey(const Key('ring-emergency-stop-button'));
    await tester.ensureVisible(emergencyBtn);
    await tester.pumpAndSettle();
    await tester.tap(emergencyBtn);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('emergency-stop-confirm-button')));
    await tester.pumpAndSettle();

    final methodNames = calls.map((c) => c.method).toList();
    expect(methodNames, contains('getPendingAlarmLaunch'));
    expect(methodNames, contains('stopActiveAlarm'));
    expect(methodNames, contains('releaseAlarmWindowFlags'));
    expect(mockRepo.getById(42)?.enabled, isFalse);
  });
}
