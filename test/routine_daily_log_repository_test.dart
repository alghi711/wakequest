import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm_log.dart';
import 'package:wakequest/core/models/routine_models.dart';
import 'package:wakequest/core/repositories/alarm_log_repository.dart';
import 'package:wakequest/core/repositories/routine_daily_log_repository.dart';
import 'package:wakequest/core/repositories/routine_repository.dart';

void main() {
  sqfliteFfiInit();

  late WakeQuestDatabase database;
  late SqliteRoutineRepository routineRepo;
  late SqliteRoutineDailyLogRepository dailyLogRepo;
  late SqliteAlarmLogRepository alarmLogRepo;

  setUp(() async {
    database = WakeQuestDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    routineRepo = SqliteRoutineRepository(database: database);
    dailyLogRepo = SqliteRoutineDailyLogRepository(
      database: database,
      routineRepository: routineRepo,
      nowProvider: () => DateTime(2026, 11, 27, 6, 30),
    );
    alarmLogRepo = SqliteAlarmLogRepository(database: database);
  });

  tearDown(() async {
    await database.close();
  });

  test('persists daily check-off and skip states, syncs alarm_logs percentage, and resets cleanly',
      () async {
    final day = DateTime(2026, 11, 27, 6, 30);
    final items = await routineRepo.fetchItems(enabledOnly: true);
    expect(items, hasLength(5));

    final alarmLog = await alarmLogRepo.insertLog(
      AlarmLog(
        alarmLabelSnapshot: 'Bangun Pagi',
        scheduledAt: day,
        dismissedAt: day,
        finalStatus: AlarmLogStatus.dismissed,
        createdAt: day,
      ),
    );

    // Mark 2 items DONE and 1 item SKIPPED linked to alarmLog
    await dailyLogRepo.setItemStatus(
      date: day,
      routineItemId: items[0].id,
      status: RoutineLogStatus.done,
      alarmLogId: alarmLog.id,
    );
    await dailyLogRepo.setItemStatus(
      date: day,
      routineItemId: items[1].id,
      status: RoutineLogStatus.done,
      alarmLogId: alarmLog.id,
    );
    await dailyLogRepo.setItemStatus(
      date: day,
      routineItemId: items[2].id,
      status: RoutineLogStatus.skipped,
      alarmLogId: alarmLog.id,
    );

    final snapshot = await dailyLogRepo.fetchDailySnapshot(day);
    expect(snapshot.completedCount, 2);
    expect(snapshot.skippedCount, 1);
    expect(snapshot.completionPercent, 40);

    // Parent alarm_log routine_completion_percent updated automatically!
    final refreshedAlarmLog = await alarmLogRepo.fetchById(alarmLog.id);
    expect(refreshedAlarmLog?.routineCompletionPercent, 40);

    final counts = await dailyLogRepo.fetchDailyDoneCounts(
      startDate: DateTime(2026, 11, 25),
      endDate: DateTime(2026, 11, 27),
    );
    expect(counts['2026-11-27'], 2);

    // Reset day clears all check-offs
    await dailyLogRepo.resetDate(day);
    final resetSnapshot = await dailyLogRepo.fetchDailySnapshot(day);
    expect(resetSnapshot.completedCount, 0);
    expect(resetSnapshot.skippedCount, 0);
  });
}
