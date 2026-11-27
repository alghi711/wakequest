import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/qr_target_service.dart';

void main() {
  sqfliteFfiInit();

  late WakeQuestDatabase database;
  late SqliteAlarmRepository alarmRepo;
  late QrTargetService service;

  setUp(() async {
    database = WakeQuestDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    alarmRepo = SqliteAlarmRepository(database: database);
    await alarmRepo.initialize();
    service = QrTargetService(
      database: database,
      nowProvider: () => DateTime(2026, 11, 27, 6, 0),
    );
  });

  tearDown(() async {
    await database.close();
  });

  test('performs library upsert, update, delete, and alarm QR target assignment cleanly',
      () async {
    // Register & upsert duplicate payload cleanly
    final e1 = await service.registerInLibrary(
      label: 'QR Kamar Mandi',
      qrValue: 'WQ-BATH-01',
      locationHint: 'Wastafel',
    );
    final e1Updated = await service.registerInLibrary(
      label: 'QR Wastafel Utama',
      qrValue: 'WQ-BATH-01',
      locationHint: 'Sebelah cermin',
    );
    expect(e1Updated.id, e1.id);
    expect(e1Updated.label, 'QR Wastafel Utama');
    expect(await service.fetchLibrary(), hasLength(1));

    // Update & verify
    final renamed = await service.updateLibraryEntry(
      id: e1.id,
      label: 'QR Kamar Mandi Atas',
    );
    expect(renamed?.label, 'QR Kamar Mandi Atas');

    // Bind QR to an alarm
    final now = DateTime(2026, 11, 27, 6, 0);
    final alarm = await alarmRepo.createAlarmAsync(
      Alarm(
        id: 0,
        label: 'Bangun Pagi',
        hour: 6,
        minute: 0,
        createdAt: now,
        updatedAt: now,
      ),
    );

    final assigned = await service.assignQrToAlarm(
      alarmId: alarm.id,
      label: 'QR Dapur',
      qrValue: 'WQ-KITCHEN-02',
      locationHint: 'Dispenser',
    );
    expect(assigned.qrValue, 'WQ-KITCHEN-02');
    expect(await service.fetchLibrary(), hasLength(2));

    final fetched = await service.fetchTargetForAlarm(alarm.id);
    expect(fetched?.qrValue, 'WQ-KITCHEN-02');
    expect(fetched?.locationHint, 'Dispenser');

    // Remove alarm target & delete library item
    expect(await service.removeTargetForAlarm(alarm.id), isTrue);
    expect(await service.fetchTargetForAlarm(alarm.id), isNull);
    expect(await service.deleteLibraryEntry(e1.id), isTrue);
    expect(await service.fetchLibrary(), hasLength(1));
  });
}
