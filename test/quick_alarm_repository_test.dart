import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/models/quick_alarm_request.dart';
import 'package:wakequest/core/repositories/quick_alarm_repository.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/quick_alarm_validation_service.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  group('QuickAlarmDraft & QuickAlarmRepository', () {
    late WakeQuestDatabase wakeDb;
    late SqliteAlarmRepository alarmRepo;
    late QuickAlarmRepository quickRepo;

    setUp(() async {
      wakeDb = WakeQuestDatabase(
        factory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      alarmRepo = SqliteAlarmRepository(database: wakeDb);
      await alarmRepo.initialize();
      quickRepo = QuickAlarmRepository(alarmRepository: alarmRepo);
    });

    tearDown(() async {
      await wakeDb.close();
    });

    test('persists quick alarms separately from regular alarms in SQLite',
        () async {
      final ref = DateTime(2026, 11, 26, 14, 10);

      // Regular non-quick alarm
      await alarmRepo.createAlarmAsync(
        Alarm(
          id: 0,
          label: 'Alarm Biasa',
          hour: 6,
          minute: 0,
          enabled: true,
          quickAlarm: false,
          createdAt: ref,
          updatedAt: ref,
        ),
      );

      final record = await quickRepo.createQuickAlarm(
        const QuickAlarmDraft(
          durationMinutes: 25,
          label: 'Power Nap',
          enableMathChallenge: true,
        ),
        reference: ref,
      );

      expect(record.alarm.quickAlarm, isTrue);
      expect(record.alarm.formattedTime, '14:35');
      expect(record.targetTime, DateTime(2026, 11, 26, 14, 35));
      expect(record.alarm.challenges.single.type, ChallengeType.math);

      final quickList = await quickRepo.fetchActiveQuickAlarms();
      expect(quickList.length, 1);
      expect(quickList.first.id, record.alarm.id);

      // Cancel quick alarm deletes it cleanly
      expect(await quickRepo.cancelQuickAlarm(record.alarm.id), isTrue);
      expect(await quickRepo.fetchAllQuickAlarms(), isEmpty);
      expect((await alarmRepo.fetchAllAlarms()).length, 1);
    });

    test('rejects invalid zero or over-24h duration', () async {
      await expectLater(
        () => quickRepo.createQuickAlarm(
          const QuickAlarmDraft(durationMinutes: 0),
        ),
        throwsA(isA<QuickAlarmValidationException>()),
      );

      await expectLater(
        () => quickRepo.createQuickAlarm(
          const QuickAlarmDraft(durationMinutes: 1440),
        ),
        throwsA(isA<QuickAlarmValidationException>()),
      );
    });
  });
}
