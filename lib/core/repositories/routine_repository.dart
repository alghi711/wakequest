import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/routine_models.dart';

/// Offline SQLite repository for Morning Routines (`routines`) and ordered
/// checklist activities (`routine_items`), guaranteeing contiguous `0..n-1` order.
class SqliteRoutineRepository {
  SqliteRoutineRepository({
    required this.database,
    DateTime Function()? nowProvider,
  }) : _nowProvider = nowProvider ?? DateTime.now;

  final WakeQuestDatabase database;
  final DateTime Function() _nowProvider;

  Future<RoutineRecord> ensureActiveRoutine() async {
    final db = await database.open();
    final rows = await db.query(
      DbTables.routines,
      where: 'is_active = 1',
      orderBy: 'id ASC',
      limit: 1,
    );
    if (rows.isNotEmpty) {
      return RoutineRecord.fromDbMap(rows.first);
    }

    final now = _nowProvider();
    final id = await db.insert(DbTables.routines, {
      'name': 'Rutinitas Pagi Utama',
      'is_active': 1,
      'created_at': now.toIso8601String(),
      'updated_at': now.toIso8601String(),
    });
    return RoutineRecord(
      id: id,
      name: 'Rutinitas Pagi Utama',
      isActive: true,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<List<RoutineItemRecord>> fetchItems({
    int? routineId,
    bool enabledOnly = false,
  }) async {
    final targetRoutineId = routineId ?? (await ensureActiveRoutine()).id;
    final db = await database.open();
    final rows = await db.query(
      DbTables.routineItems,
      where: enabledOnly
          ? 'routine_id = ? AND is_enabled = 1'
          : 'routine_id = ?',
      whereArgs: [targetRoutineId],
      orderBy: 'order_index ASC, id ASC',
    );
    return rows.map(RoutineItemRecord.fromDbMap).toList(growable: false);
  }

  Future<RoutineItemRecord> addItem({
    int? routineId,
    required String title,
    int durationMin = 5,
    String iconCode = 'sun',
    bool isEnabled = true,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      throw ArgumentError('Judul aktivitas rutinitas tidak boleh kosong.');
    }

    final targetRoutineId = routineId ?? (await ensureActiveRoutine()).id;
    final existing = await fetchItems(routineId: targetRoutineId);
    final nextOrder = existing.length;
    final now = _nowProvider();
    final db = await database.open();

    final id = await db.insert(DbTables.routineItems, {
      'routine_id': targetRoutineId,
      'title': cleanTitle,
      'order_index': nextOrder,
      'is_enabled': isEnabled ? 1 : 0,
      'duration_min': durationMin.clamp(1, 120),
      'icon_code': iconCode.trim().isEmpty ? 'sun' : iconCode.trim(),
      'created_at': now.toIso8601String(),
    });

    await db.update(
      DbTables.routines,
      {'updated_at': now.toIso8601String()},
      where: 'id = ?',
      whereArgs: [targetRoutineId],
    );

    return RoutineItemRecord(
      id: id,
      routineId: targetRoutineId,
      title: cleanTitle,
      orderIndex: nextOrder,
      isEnabled: isEnabled,
      durationMin: durationMin.clamp(1, 120),
      iconCode: iconCode.trim().isEmpty ? 'sun' : iconCode.trim(),
      createdAt: now,
    );
  }

  Future<RoutineItemRecord?> updateItem(RoutineItemRecord item) async {
    final cleanTitle = item.title.trim();
    if (cleanTitle.isEmpty) {
      throw ArgumentError('Judul aktivitas rutinitas tidak boleh kosong.');
    }
    final db = await database.open();
    final updatedCount = await db.update(
      DbTables.routineItems,
      {
        'title': cleanTitle,
        'duration_min': item.durationMin.clamp(1, 120),
        'icon_code': item.iconCode.trim().isEmpty ? 'sun' : item.iconCode.trim(),
        'is_enabled': item.isEnabled ? 1 : 0,
        'order_index': item.orderIndex < 0 ? 0 : item.orderIndex,
      },
      where: 'id = ?',
      whereArgs: [item.id],
    );
    if (updatedCount == 0) return null;

    await db.update(
      DbTables.routines,
      {'updated_at': _nowProvider().toIso8601String()},
      where: 'id = ?',
      whereArgs: [item.routineId],
    );

    final rows = await db.query(
      DbTables.routineItems,
      where: 'id = ?',
      whereArgs: [item.id],
      limit: 1,
    );
    return rows.isEmpty ? null : RoutineItemRecord.fromDbMap(rows.first);
  }

  /// Deletes [itemId] and re-compacts `order_index` to `0..n-1` atomically.
  Future<bool> deleteItem(int itemId) async {
    final db = await database.open();
    final existingRows = await db.query(
      DbTables.routineItems,
      columns: ['id', 'routine_id'],
      where: 'id = ?',
      whereArgs: [itemId],
      limit: 1,
    );
    if (existingRows.isEmpty) return false;
    final routineId = existingRows.first['routine_id'] as int;

    await db.transaction((txn) async {
      await txn.delete(
        DbTables.routineItems,
        where: 'id = ?',
        whereArgs: [itemId],
      );
      final remaining = await txn.query(
        DbTables.routineItems,
        columns: ['id'],
        where: 'routine_id = ?',
        whereArgs: [routineId],
        orderBy: 'order_index ASC, id ASC',
      );
      for (var i = 0; i < remaining.length; i++) {
        await txn.update(
          DbTables.routineItems,
          {'order_index': i},
          where: 'id = ?',
          whereArgs: [remaining[i]['id']],
        );
      }
      await txn.update(
        DbTables.routines,
        {'updated_at': _nowProvider().toIso8601String()},
        where: 'id = ?',
        whereArgs: [routineId],
      );
    });
    return true;
  }

  /// Atomically reorders items within [routineId] to match [orderedItemIds].
  Future<List<RoutineItemRecord>> reorderItems({
    required int routineId,
    required List<int> orderedItemIds,
  }) async {
    final current = await fetchItems(routineId: routineId);
    final byId = <int, RoutineItemRecord>{
      for (final item in current) item.id: item,
    };

    final nextOrder = <RoutineItemRecord>[];
    for (final id in orderedItemIds) {
      final found = byId.remove(id);
      if (found != null) nextOrder.add(found);
    }
    for (final item in current) {
      if (byId.containsKey(item.id)) nextOrder.add(item);
    }

    final db = await database.open();
    await db.transaction((txn) async {
      for (var i = 0; i < nextOrder.length; i++) {
        await txn.update(
          DbTables.routineItems,
          {'order_index': i},
          where: 'id = ?',
          whereArgs: [nextOrder[i].id],
        );
      }
      await txn.update(
        DbTables.routines,
        {'updated_at': _nowProvider().toIso8601String()},
        where: 'id = ?',
        whereArgs: [routineId],
      );
    });

    return fetchItems(routineId: routineId);
  }
}
