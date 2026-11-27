import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/qr_photo_targets.dart';

/// Offline SQLite CRUD service managing reusable registered QR codes
/// (`registered_qr_library`) and per-alarm QR targets (`qr_targets`).
class QrTargetService {
  QrTargetService({
    required this.database,
    DateTime Function()? nowProvider,
  }) : _nowProvider = nowProvider ?? DateTime.now;

  final WakeQuestDatabase database;
  final DateTime Function() _nowProvider;

  Future<RegisteredQrEntry> registerInLibrary({
    required String label,
    required String qrValue,
    String locationHint = '',
  }) async {
    final cleanVal = qrValue.trim();
    if (cleanVal.isEmpty) {
      throw ArgumentError('Nilai QR Code tidak boleh kosong.');
    }
    final cleanLabel =
        label.trim().isEmpty ? 'QR Code Terdaftar' : label.trim();
    final cleanHint = locationHint.trim();
    final now = _nowProvider();
    final db = await database.open();

    final existing = await db.query(
      DbTables.registeredQrLibrary,
      where: 'qr_value = ?',
      whereArgs: [cleanVal],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      final id = existing.first['id'] as int;
      await db.update(
        DbTables.registeredQrLibrary,
        {
          'label': cleanLabel,
          'location_hint': cleanHint,
          'updated_at': now.toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      return (await fetchLibraryEntryById(id))!;
    }

    final id = await db.insert(DbTables.registeredQrLibrary, {
      'label': cleanLabel,
      'qr_value': cleanVal,
      'location_hint': cleanHint,
      'created_at': now.toIso8601String(),
      'updated_at': now.toIso8601String(),
    });
    return (await fetchLibraryEntryById(id))!;
  }

  Future<List<RegisteredQrEntry>> fetchLibrary() async {
    final db = await database.open();
    final rows = await db.query(
      DbTables.registeredQrLibrary,
      orderBy: 'updated_at DESC, id DESC',
    );
    return rows.map(RegisteredQrEntry.fromDbMap).toList(growable: false);
  }

  Future<RegisteredQrEntry?> fetchLibraryEntryById(int id) async {
    final db = await database.open();
    final rows = await db.query(
      DbTables.registeredQrLibrary,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return RegisteredQrEntry.fromDbMap(rows.first);
  }

  Future<RegisteredQrEntry?> updateLibraryEntry({
    required int id,
    required String label,
    String? locationHint,
  }) async {
    final existing = await fetchLibraryEntryById(id);
    if (existing == null) return null;

    final now = _nowProvider();
    final db = await database.open();
    await db.update(
      DbTables.registeredQrLibrary,
      {
        'label': label.trim().isEmpty ? existing.label : label.trim(),
        'location_hint': locationHint?.trim() ?? existing.locationHint,
        'updated_at': now.toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    return fetchLibraryEntryById(id);
  }

  Future<bool> deleteLibraryEntry(int id) async {
    final db = await database.open();
    final count = await db.delete(
      DbTables.registeredQrLibrary,
      where: 'id = ?',
      whereArgs: [id],
    );
    return count > 0;
  }

  /// Atomically assigns a QR target to [alarmId], replacing any prior active
  /// QR target on that alarm and optionally saving it into the shared library.
  Future<QrTargetRecord> assignQrToAlarm({
    required int alarmId,
    required String label,
    required String qrValue,
    String locationHint = '',
    bool alsoRegisterInLibrary = true,
  }) async {
    final cleanVal = qrValue.trim();
    if (cleanVal.isEmpty) {
      throw ArgumentError('Nilai QR Code untuk alarm tidak boleh kosong.');
    }
    final cleanLabel =
        label.trim().isEmpty ? 'QR Code Terdaftar' : label.trim();
    final cleanHint = locationHint.trim();
    final now = _nowProvider();
    final db = await database.open();

    late int targetId;
    await db.transaction((txn) async {
      await txn.delete(
        DbTables.qrTargets,
        where: 'alarm_id = ?',
        whereArgs: [alarmId],
      );
      targetId = await txn.insert(DbTables.qrTargets, {
        'alarm_id': alarmId,
        'qr_value': cleanVal,
        'label': cleanLabel,
        'location_hint': cleanHint,
        'is_active': 1,
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      });
    });

    if (alsoRegisterInLibrary) {
      await registerInLibrary(
        label: cleanLabel,
        qrValue: cleanVal,
        locationHint: cleanHint,
      );
    }

    return QrTargetRecord(
      id: targetId,
      alarmId: alarmId,
      qrValue: cleanVal,
      label: cleanLabel,
      locationHint: cleanHint,
      isActive: true,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<QrTargetRecord?> fetchTargetForAlarm(int alarmId) async {
    final db = await database.open();
    final rows = await db.query(
      DbTables.qrTargets,
      where: 'alarm_id = ? AND is_active = 1',
      whereArgs: [alarmId],
      orderBy: 'id DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return QrTargetRecord.fromDbMap(rows.first);
  }

  Future<bool> removeTargetForAlarm(int alarmId) async {
    final db = await database.open();
    final deleted = await db.delete(
      DbTables.qrTargets,
      where: 'alarm_id = ?',
      whereArgs: [alarmId],
    );
    return deleted > 0;
  }
}
