import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm_log.dart';
import 'package:wakequest/core/repositories/alarm_log_repository.dart';
import 'package:wakequest/core/services/alarm_statistics_service.dart';

void main() {
  sqfliteFfiInit();

  late WakeQuestDatabase database;
  late SqliteAlarmLogRepository logRepo;
  late AlarmStatisticsService statsService;

  setUp(() async {
    database = WakeQuestDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    logRepo = SqliteAlarmLogRepository(database: database);
    statsService = AlarmStatisticsService(
      database: database,
      nowProvider: () => DateTime(2026, 11, 27, 8, 0),
    );
  });

  tearDown(() async {
    await database.close();
  });

  test('returns clean empty report when no wake-up logs exist', () async {
    final empty = await statsService.computeWeeklyStats();
    expect(empty.isEmpty, isTrue);
    expect(empty.averageWakeTimeLabel, '--:--');
    expect(empty.totalEvents, 0);
    expect(empty.currentStreakDays, 0);
  });

  test('aggregates daily and 7-day weekly wake-up time, snooze, challenge rate, emergency stops, and streak',
      () async {
    Future<void> seed({
      required DateTime at,
      required int snoozes,
      required bool emergency,
      required int routinePct,
    }) async {
      await logRepo.insertLog(
        AlarmLog(
          alarmLabelSnapshot: 'Bangun Pagi',
          scheduledAt: at,
          firedAt: at,
          dismissedAt: at,
          snoozeCount: snoozes,
          challengeCompleted: !emergency,
          emergencyStopped: emergency,
          routineCompletionPercent: routinePct,
          finalStatus: emergency
              ? AlarmLogStatus.emergencyStopped
              : AlarmLogStatus.dismissed,
          createdAt: at,
        ),
      );
    }

    // 3 recent consecutive clean days + 1 older emergency stop day
    await seed(
      at: DateTime(2026, 11, 27, 5, 30),
      snoozes: 0,
      emergency: false,
      routinePct: 100,
    );
    await seed(
      at: DateTime(2026, 11, 26, 5, 40),
      snoozes: 1,
      emergency: false,
      routinePct: 80,
    );
    await seed(
      at: DateTime(2026, 11, 25, 5, 50),
      snoozes: 0,
      emergency: false,
      routinePct: 60,
    );
    await seed(
      at: DateTime(2026, 11, 24, 6, 0),
      snoozes: 2,
      emergency: true,
      routinePct: 20,
    );

    final daily = await statsService.computeDailyStats(
      DateTime(2026, 11, 27),
    );
    expect(daily, isNotNull);
    expect(daily!.formattedWakeTime, '05:30');
    expect(daily.hadZeroSnooze, isTrue);
    expect(daily.routineCompletionPercent, 100);

    final weekly = await statsService.computeWeeklyStats();
    expect(weekly.totalEvents, 4);
    expect(weekly.averageWakeTimeLabel, '05:45');
    expect(weekly.earliestWakeTimeLabel, '05:30');
    expect(weekly.latestWakeTimeLabel, '06:00');
    expect(weekly.totalSnoozes, 3);
    expect(weekly.zeroSnoozeDaysCount, 2);
    expect(weekly.challengeSuccessPercent, 75);
    expect(weekly.emergencyStopCount, 1);
    expect(weekly.routineAveragePercent, 65);
    expect(weekly.currentStreakDays, 3);
    expect(weekly.dailyBuckets, hasLength(4));
  });
}
