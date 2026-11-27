import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/repositories/routine_repository.dart';

void main() {
  sqfliteFfiInit();

  late WakeQuestDatabase database;
  late SqliteRoutineRepository repo;

  setUp(() async {
    database = WakeQuestDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    repo = SqliteRoutineRepository(
      database: database,
      nowProvider: () => DateTime(2026, 11, 27, 6, 0),
    );
  });

  tearDown(() async {
    await database.close();
  });

  test('loads seeded default routine, adds, edits, reorders, and deletes items with compacted order',
      () async {
    final routine = await repo.ensureActiveRoutine();
    expect(routine.name, 'Rutinitas Pagi Utama');

    final initial = await repo.fetchItems(routineId: routine.id);
    expect(initial, hasLength(5));
    expect(initial.map((e) => e.orderIndex).toList(), [0, 1, 2, 3, 4]);

    // Add 6th item
    final added = await repo.addItem(
      routineId: routine.id,
      title: 'Baca buku 10 menit',
      durationMin: 10,
      iconCode: 'book',
    );
    expect(added.orderIndex, 5);

    // Edit added item
    final edited = await repo.updateItem(
      added.copyWith(title: 'Baca buku 15 menit', durationMin: 15),
    );
    expect(edited?.title, 'Baca buku 15 menit');
    expect(edited?.durationMin, 15);

    // Move added item to index 0
    final reordered = await repo.reorderItems(
      routineId: routine.id,
      orderedItemIds: [added.id, ...initial.map((e) => e.id)],
    );
    expect(reordered.first.id, added.id);
    expect(reordered.map((e) => e.orderIndex).toList(), [0, 1, 2, 3, 4, 5]);

    // Delete item at index 1 and confirm order compacts to 0..4
    expect(await repo.deleteItem(reordered[1].id), isTrue);
    final afterDelete = await repo.fetchItems(routineId: routine.id);
    expect(afterDelete, hasLength(5));
    expect(afterDelete.map((e) => e.orderIndex).toList(), [0, 1, 2, 3, 4]);
  });
}
