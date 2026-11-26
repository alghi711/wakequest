import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:wakequest/core/database/database_migrations.dart';

class WakeQuestDatabase {
  WakeQuestDatabase({
    this.dbName = 'wakequest.db',
    this.factory,
    this.customPath,
  });

  final String dbName;
  final DatabaseFactory? factory;
  final String? customPath;

  Database? _db;

  Future<Database> open() async {
    if (_db != null && _db!.isOpen) {
      return _db!;
    }

    final dbPath = customPath ?? p.join(await getDatabasesPath(), dbName);
    final options = OpenDatabaseOptions(
      version: DatabaseMigrations.currentVersion,
      onConfigure: DatabaseMigrations.onConfigure,
      onCreate: DatabaseMigrations.onCreate,
      onUpgrade: DatabaseMigrations.onUpgrade,
    );

    if (factory != null) {
      _db = await factory!.openDatabase(dbPath, options: options);
    } else {
      _db = await openDatabase(
        dbPath,
        version: DatabaseMigrations.currentVersion,
        onConfigure: DatabaseMigrations.onConfigure,
        onCreate: DatabaseMigrations.onCreate,
        onUpgrade: DatabaseMigrations.onUpgrade,
      );
    }
    return _db!;
  }

  Future<void> close() async {
    final db = _db;
    _db = null;
    if (db != null && db.isOpen) {
      await db.close();
    }
  }
}
