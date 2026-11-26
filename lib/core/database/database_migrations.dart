import 'package:sqflite/sqflite.dart';
import 'package:wakequest/core/database/database_schema.dart';

typedef MigrationStep = Future<void> Function(Transaction txn);

class DatabaseMigrations {
  static const int currentVersion = 4;

  static final Map<int, MigrationStep> _migrations = <int, MigrationStep>{
    1: _migrateToV1,
    2: _migrateToV2,
    3: _migrateToV3,
    4: _migrateToV4,
  };

  static Future<void> onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  static Future<void> onCreate(Database db, int version) async {
    await onUpgrade(db, 0, version);
  }

  static Future<void> onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    await db.transaction((txn) async {
      for (var nextVersion = oldVersion + 1;
          nextVersion <= newVersion;
          nextVersion++) {
        final step = _migrations[nextVersion];
        if (step != null) {
          await step(txn);
        }
      }
    });
  }

  static Future<void> _migrateToV1(Transaction txn) async {
    for (final ddl in DbSchemaV1.createTableStatements) {
      await txn.execute(ddl);
    }
    for (final indexSql in DbSchemaV1.createIndexStatements) {
      await txn.execute(indexSql);
    }

    final isoNow = DateTime.now().toIso8601String();

    for (final challenge in DbSchemaV1.defaultChallengesSeed(isoNow)) {
      await txn.insert(
        DbTables.challenges,
        challenge,
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    final existingSettings = await txn.query(DbTables.appSettings, limit: 1);
    if (existingSettings.isEmpty) {
      await txn.insert(DbTables.appSettings, {
        'default_snooze_minutes': 5,
        'max_snooze_count': 3,
        'gentle_wake_enabled': 1,
        'safe_volume_limit': 80,
        'theme_mode': 'LIGHT',
        'onboarding_completed': 0,
        'created_at': isoNow,
        'updated_at': isoNow,
      });
    }
  }

  static Future<void> _migrateToV2(Transaction txn) async {
    await txn.execute(
      'ALTER TABLE ${DbTables.alarms} ADD COLUMN quick_target_at TEXT',
    );
  }

  static Future<void> _migrateToV3(Transaction txn) async {
    await txn.execute(
      "ALTER TABLE ${DbTables.alarmLogs} ADD COLUMN alarm_label_snapshot TEXT NOT NULL DEFAULT ''",
    );
    await txn.execute(
      'ALTER TABLE ${DbTables.alarmLogs} ADD COLUMN wakeup_check_scheduled_at TEXT',
    );
    await txn.execute(
      'ALTER TABLE ${DbTables.alarmLogs} ADD COLUMN wakeup_check_confirmed_at TEXT',
    );
    await txn.execute(
      'ALTER TABLE ${DbTables.alarmLogs} ADD COLUMN final_volume_percent INTEGER NOT NULL DEFAULT 0',
    );
    await txn.execute(
      'CREATE INDEX IF NOT EXISTS idx_alarm_logs_status_created ON ${DbTables.alarmLogs}(final_status, created_at DESC)',
    );
    await txn.execute(
      'CREATE INDEX IF NOT EXISTS idx_alarm_logs_dismissed_at ON ${DbTables.alarmLogs}(dismissed_at DESC)',
    );
  }

  static Future<void> _migrateToV4(Transaction txn) async {
    await txn.execute(
      'ALTER TABLE ${DbTables.alarmChallenges} ADD COLUMN updated_at TEXT',
    );
    await txn.execute(
      'ALTER TABLE ${DbTables.alarmChallenges} ADD COLUMN time_limit_sec INTEGER NOT NULL DEFAULT 0',
    );
    await txn.execute(
      'ALTER TABLE ${DbTables.alarmChallenges} ADD COLUMN max_attempts INTEGER NOT NULL DEFAULT 0',
    );
    await txn.execute(
      'ALTER TABLE ${DbTables.challengeAttempts} ADD COLUMN alarm_challenge_id INTEGER',
    );
    await txn.execute(
      "ALTER TABLE ${DbTables.challengeAttempts} ADD COLUMN difficulty TEXT NOT NULL DEFAULT 'MEDIUM'",
    );
    await txn.execute(
      'ALTER TABLE ${DbTables.challengeAttempts} ADD COLUMN duration_ms INTEGER NOT NULL DEFAULT 0',
    );
    await txn.execute(
      'CREATE INDEX IF NOT EXISTS idx_alarm_challenges_challenge_id ON ${DbTables.alarmChallenges}(challenge_id)',
    );
    await txn.execute(
      'CREATE INDEX IF NOT EXISTS idx_challenge_attempts_challenge_success ON ${DbTables.challengeAttempts}(challenge_id, success)',
    );
  }
}
