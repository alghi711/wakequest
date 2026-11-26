import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_log.dart';
import 'package:wakequest/core/repositories/alarm_log_repository.dart';
import 'package:wakequest/core/services/full_screen_notification_service.dart';
import 'package:wakequest/core/services/native_alarm_scheduler.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
  });

  group('FullScreenNotificationService', () {
    const channel = NativeAlarmScheduler.defaultChannel;
    late bool fullScreenAllowed;
    Map<String, Object?>? pendingLaunch;
    Map<String, Object?>? pendingEmergencyStop;

    setUp(() {
      fullScreenAllowed = true;
      pendingLaunch = null;
      pendingEmergencyStop = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        switch (call.method) {
          case 'canUseFullScreenIntent':
            return fullScreenAllowed;
          case 'triggerFullScreenNotification':
            return <String, Object?>{
              'shown': true,
              'usedFullScreenIntent': fullScreenAllowed,
              'emergencyActionAttached': true,
            };
          case 'getPendingAlarmLaunch':
            final out = pendingLaunch;
            pendingLaunch = null;
            return out;
          case 'consumeLastEmergencyStopEvent':
            final out = pendingEmergencyStop;
            pendingEmergencyStop = null;
            return out;
          default:
            return null;
        }
      });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test(
        'triggers full-screen notification with emergency action and handles fallback when denied',
        () async {
      const service = FullScreenNotificationService();
      final now = DateTime(2026, 11, 26, 5, 30);
      final alarm = Alarm(
        id: 12,
        label: 'Bangun Subuh',
        hour: 5,
        minute: 30,
        createdAt: now,
        updatedAt: now,
      );

      // With permission granted
      final ok = await service.showAlarmNotification(alarm);
      expect(ok.shown, isTrue);
      expect(ok.usedFullScreenIntent, isTrue);
      expect(ok.emergencyActionAttached, isTrue);
      expect(ok.fallbackAdvisory, isNull);

      // With Android 14+ full-screen intent denied -> fallback advisory still attaches emergency stop
      fullScreenAllowed = false;
      final fallback = await service.showAlarmNotification(alarm);
      expect(fallback.shown, isTrue);
      expect(fallback.usedFullScreenIntent, isFalse);
      expect(fallback.emergencyActionAttached, isTrue);
      expect(fallback.fallbackAdvisory, isNotNull);
    });

    test(
        'consumes pending lock-screen launch payload and reconciles notification Emergency Stop into SQLite',
        () async {
      const service = FullScreenNotificationService();
      final wakeDb = WakeQuestDatabase(
        factory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      final logRepo = SqliteAlarmLogRepository(database: wakeDb);

      pendingLaunch = <String, Object?>{
        'alarmId': 7,
        'label': 'Kuliah Pagi',
        'fullScreenGranted': true,
      };
      final launch = await service.consumePendingAlarmLaunch();
      expect(launch?.alarmId, 7);
      expect(launch?.label, 'Kuliah Pagi');
      expect(await service.consumePendingAlarmLaunch(), isNull);

      final stoppedAt = DateTime(2026, 11, 26, 6, 1, 0);
      pendingEmergencyStop = <String, Object?>{
        'alarmId': 7,
        'stoppedAtMillis': stoppedAt.millisecondsSinceEpoch,
      };

      final log = await service.reconcileBackgroundEmergencyStop(
        logRepo,
        labelFallback: 'Kuliah Pagi',
      );
      expect(log, isNotNull);
      expect(log!.finalStatus, AlarmLogStatus.emergencyStopped);
      expect(log.emergencyStopped, isTrue);
      expect(log.alarmLabelSnapshot, 'Kuliah Pagi');
      expect(await logRepo.fetchRecent(status: AlarmLogStatus.emergencyStopped), hasLength(1));

      await wakeDb.close();
    });
  });
}
