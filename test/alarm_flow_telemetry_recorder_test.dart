import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm_log.dart';
import 'package:wakequest/core/repositories/alarm_log_repository.dart';
import 'package:wakequest/core/services/alarm_flow_telemetry_recorder.dart';
import 'package:wakequest/core/services/alarm_statistics_service.dart';
import 'package:wakequest/features/ringing/presentation/alarm_ring_page.dart';
import 'package:wakequest/features/ringing/presentation/widgets/alarm_completion_summary_sheet.dart';

void main() {
  sqfliteFfiInit();

  late WakeQuestDatabase database;
  late SqliteAlarmLogRepository logRepo;
  late AlarmFlowTelemetryRecorder recorder;
  late AlarmStatisticsService statsService;

  setUp(() async {
    database = WakeQuestDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    logRepo = SqliteAlarmLogRepository(database: database);
    recorder = AlarmFlowTelemetryRecorder(
      logRepository: logRepo,
      nowProvider: () => DateTime(2026, 11, 27, 6, 30),
    );
    statsService = AlarmStatisticsService(
      database: database,
      nowProvider: () => DateTime(2026, 11, 27, 8, 0),
    );
  });

  tearDown(() async {
    await database.close();
  });

  test('records snooze, challenge pass, routine completion, and emergency stop from alarm flow into stats',
      () async {
    // 1. Snooze event followed by challenge completion on the same log row
    final snoozeLog = await recorder.recordFlowSummary(
      summary: AlarmCompletionSummary(
        alarmLabel: 'Bangun Kerja',
        dismissedAt: DateTime(2026, 11, 27, 5, 30),
        action: AlarmRingAction.snoozed,
        snoozeCount: 1,
        challengesCompleted: 0,
        totalChallenges: 2,
      ),
    );
    expect(snoozeLog.finalStatus, AlarmLogStatus.snoozed);
    expect(snoozeLog.snoozeCount, 1);

    final completedLog = await recorder.recordFlowSummary(
      activeLogId: snoozeLog.id,
      summary: AlarmCompletionSummary(
        alarmLabel: 'Bangun Kerja',
        dismissedAt: DateTime(2026, 11, 27, 5, 35),
        action: AlarmRingAction.startChallenge,
        snoozeCount: 1,
        challengesCompleted: 2,
        totalChallenges: 2,
        challengeAttempts: 3,
      ),
      finalVolumePercent: 70,
    );
    expect(completedLog.id, snoozeLog.id);
    expect(completedLog.finalStatus, AlarmLogStatus.dismissed);
    expect(completedLog.challengeCompleted, isTrue);
    expect(completedLog.challengesCompletedCount, 2);
    expect(completedLog.challengeAttempts, 3);

    await recorder.attachRoutineCompletion(
      alarmLogId: completedLog.id,
      routineCompletionPercent: 80,
    );

    // 2. Emergency Stop event on previous day
    final emergencyLog = await recorder.recordFlowSummary(
      summary: AlarmCompletionSummary(
        alarmLabel: 'Alarm Darurat',
        dismissedAt: DateTime(2026, 11, 26, 6, 5),
        action: AlarmRingAction.emergencyStopped,
        snoozeCount: 0,
        challengesCompleted: 0,
        totalChallenges: 2,
      ),
    );
    expect(emergencyLog.emergencyStopped, isTrue);
    expect(emergencyLog.finalStatus, AlarmLogStatus.emergencyStopped);

    // 3. Weekly statistics immediately reflect both events accurately!
    final weekly = await statsService.computeWeeklyStats();
    expect(weekly.totalEvents, 2);
    expect(weekly.totalSnoozes, 1);
    expect(weekly.challengeSuccessPercent, 50);
    expect(weekly.emergencyStopCount, 1);
    expect(weekly.currentStreakDays, 1);
  });
}
