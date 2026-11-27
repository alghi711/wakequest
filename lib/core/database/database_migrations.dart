import 'package:sqflite/sqflite.dart';
import 'package:wakequest/core/database/database_schema.dart';

typedef MigrationStep = Future<void> Function(Transaction txn);

class DatabaseMigrations {
  static const int currentVersion = 10;

  static final Map<int, MigrationStep> _migrations = <int, MigrationStep>{
    1: _migrateToV1,
    2: _migrateToV2,
    3: _migrateToV3,
    4: _migrateToV4,
    5: _migrateToV5,
    6: _migrateToV6,
    7: _migrateToV7,
    8: _migrateToV8,
    9: _migrateToV9,
    10: _migrateToV10,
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

  static Future<void> _migrateToV5(Transaction txn) async {
    await txn.execute('''
      CREATE TABLE IF NOT EXISTS ${DbTables.challengeCombinationRuns} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        alarm_id INTEGER,
        alarm_log_id INTEGER,
        total_steps INTEGER NOT NULL DEFAULT 0 CHECK(total_steps >= 0),
        current_step_index INTEGER NOT NULL DEFAULT 0 CHECK(current_step_index >= 0),
        completed_steps_json TEXT NOT NULL DEFAULT '[]',
        skipped_steps_json TEXT NOT NULL DEFAULT '[]',
        attempts_by_step_json TEXT NOT NULL DEFAULT '{}',
        status TEXT NOT NULL DEFAULT 'IN_PROGRESS',
        started_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        completed_at TEXT,
        FOREIGN KEY (alarm_id) REFERENCES ${DbTables.alarms}(id) ON DELETE SET NULL,
        FOREIGN KEY (alarm_log_id) REFERENCES ${DbTables.alarmLogs}(id) ON DELETE CASCADE
      )
    ''');

    await txn.execute('''
      CREATE TABLE IF NOT EXISTS ${DbTables.challengeCombinationPresets} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        description TEXT NOT NULL DEFAULT '',
        items_json TEXT NOT NULL DEFAULT '[]',
        is_builtin INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');

    await txn.execute(
      'CREATE INDEX IF NOT EXISTS idx_combination_runs_alarm_status ON ${DbTables.challengeCombinationRuns}(alarm_id, status)',
    );
    await txn.execute(
      'CREATE INDEX IF NOT EXISTS idx_combination_runs_log ON ${DbTables.challengeCombinationRuns}(alarm_log_id)',
    );

    final isoNow = DateTime.now().toIso8601String();
    final builtinPresets = <Map<String, Object?>>[
      {
        'name': 'Pagi Ringan',
        'description': 'Math Mudah lalu Ketik Cepat untuk bangun santai.',
        'items_json':
            '[{"code":"MATH","difficulty":"EASY","isRequired":true},{"code":"TYPING","difficulty":"EASY","isRequired":true}]',
        'is_builtin': 1,
        'created_at': isoNow,
      },
      {
        'name': 'Anti Ngantuk',
        'description': 'Kombinasi Math Sedang + Memory Sedang agar otak aktif.',
        'items_json':
            '[{"code":"MATH","difficulty":"MEDIUM","isRequired":true},{"code":"MEMORY","difficulty":"MEDIUM","isRequired":true}]',
        'is_builtin': 1,
        'created_at': isoNow,
      },
      {
        'name': 'Mode Fokus Ekstra',
        'description': 'Tiga langkah: Math Sulit, Memory Sedang, dan Puzzle Sedang.',
        'items_json':
            '[{"code":"MATH","difficulty":"HARD","isRequired":true},{"code":"MEMORY","difficulty":"MEDIUM","isRequired":true},{"code":"PUZZLE","difficulty":"MEDIUM","isRequired":false}]',
        'is_builtin': 1,
        'created_at': isoNow,
      },
    ];

    for (final preset in builtinPresets) {
      await txn.insert(
        DbTables.challengeCombinationPresets,
        preset,
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  /// v6: Normalizes `sequence_order` (contiguous 1..n per alarm) and `is_required`
  /// (strictly 0 or 1), adds composite index, and installs SQLite guard triggers.
  static Future<void> _migrateToV6(Transaction txn) async {
    await txn.execute(
      'UPDATE ${DbTables.alarmChallenges} '
      'SET is_required = CASE WHEN is_required != 0 THEN 1 ELSE 0 END',
    );

    final alarmRows = await txn.rawQuery(
      'SELECT DISTINCT alarm_id FROM ${DbTables.alarmChallenges}',
    );
    for (final alarmRow in alarmRows) {
      final alarmId = alarmRow['alarm_id'] as int;
      final items = await txn.query(
        DbTables.alarmChallenges,
        columns: ['id', 'sequence_order'],
        where: 'alarm_id = ?',
        whereArgs: [alarmId],
        orderBy: 'sequence_order ASC, id ASC',
      );
      if (items.isEmpty) continue;

      // Offset first to prevent UNIQUE(alarm_id, sequence_order) collisions
      await txn.rawUpdate(
        'UPDATE ${DbTables.alarmChallenges} '
        'SET sequence_order = sequence_order + 100000 '
        'WHERE alarm_id = ?',
        [alarmId],
      );
      for (var i = 0; i < items.length; i++) {
        await txn.update(
          DbTables.alarmChallenges,
          {'sequence_order': i + 1},
          where: 'id = ?',
          whereArgs: [items[i]['id']],
        );
      }
    }

    await txn.execute(
      'CREATE INDEX IF NOT EXISTS idx_alarm_challenges_required_order '
      'ON ${DbTables.alarmChallenges}(alarm_id, is_required DESC, sequence_order ASC)',
    );

    await txn.execute('''
      CREATE TRIGGER IF NOT EXISTS trg_alarm_challenges_insert_guard
      BEFORE INSERT ON ${DbTables.alarmChallenges}
      WHEN NEW.is_required NOT IN (0, 1) OR NEW.sequence_order < 1
      BEGIN
        SELECT RAISE(ABORT, 'INVALID_ALARM_CHALLENGE_ORDER_OR_REQUIRED');
      END
    ''');

    await txn.execute('''
      CREATE TRIGGER IF NOT EXISTS trg_alarm_challenges_update_guard
      BEFORE UPDATE ON ${DbTables.alarmChallenges}
      WHEN NEW.is_required NOT IN (0, 1) OR NEW.sequence_order < 1
      BEGIN
        SELECT RAISE(ABORT, 'INVALID_ALARM_CHALLENGE_ORDER_OR_REQUIRED');
      END
    ''');
  }

  /// v7: Enhances `qr_targets` and `photo_targets` with metadata/fallback fields
  /// and adds reusable `registered_qr_library` for offline QR target sharing.
  static Future<void> _migrateToV7(Transaction txn) async {
    await txn.execute(
      "ALTER TABLE ${DbTables.qrTargets} ADD COLUMN location_hint TEXT NOT NULL DEFAULT ''",
    );
    await txn.execute(
      'ALTER TABLE ${DbTables.qrTargets} ADD COLUMN is_active INTEGER NOT NULL DEFAULT 1',
    );
    await txn.execute(
      'ALTER TABLE ${DbTables.qrTargets} ADD COLUMN updated_at TEXT',
    );

    await txn.execute(
      "ALTER TABLE ${DbTables.photoTargets} ADD COLUMN display_name TEXT NOT NULL DEFAULT ''",
    );
    await txn.execute(
      "ALTER TABLE ${DbTables.photoTargets} ADD COLUMN fallback_challenge_code TEXT NOT NULL DEFAULT 'MATH'",
    );
    await txn.execute(
      'ALTER TABLE ${DbTables.photoTargets} ADD COLUMN is_active INTEGER NOT NULL DEFAULT 1',
    );
    await txn.execute(
      'ALTER TABLE ${DbTables.photoTargets} ADD COLUMN updated_at TEXT',
    );

    await txn.execute('''
      CREATE TABLE IF NOT EXISTS ${DbTables.registeredQrLibrary} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        label TEXT NOT NULL,
        qr_value TEXT NOT NULL UNIQUE,
        location_hint TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await txn.execute(
      'CREATE INDEX IF NOT EXISTS idx_qr_targets_alarm_active '
      'ON ${DbTables.qrTargets}(alarm_id, is_active)',
    );
    await txn.execute(
      'CREATE INDEX IF NOT EXISTS idx_photo_targets_alarm_active '
      'ON ${DbTables.photoTargets}(alarm_id, is_active)',
    );
    await txn.execute(
      'CREATE INDEX IF NOT EXISTS idx_registered_qr_library_value '
      'ON ${DbTables.registeredQrLibrary}(qr_value)',
    );
  }

  /// v8: Enriches `routines` & `routine_items` metadata, adds `routine_daily_logs`
  /// for date-indexed check-offs (supporting both post-alarm and standalone runs),
  /// and seeds a default Morning Routine if none exists.
  static Future<void> _migrateToV8(Transaction txn) async {
    await txn.execute(
      'ALTER TABLE ${DbTables.routines} ADD COLUMN updated_at TEXT',
    );
    await txn.execute(
      'ALTER TABLE ${DbTables.routineItems} ADD COLUMN duration_min INTEGER NOT NULL DEFAULT 5',
    );
    await txn.execute(
      "ALTER TABLE ${DbTables.routineItems} ADD COLUMN icon_code TEXT NOT NULL DEFAULT 'sun'",
    );
    await txn.execute(
      'ALTER TABLE ${DbTables.routineItems} ADD COLUMN created_at TEXT',
    );

    await txn.execute('''
      CREATE TABLE IF NOT EXISTS ${DbTables.routineDailyLogs} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        log_date TEXT NOT NULL,
        routine_item_id INTEGER NOT NULL,
        alarm_log_id INTEGER,
        status TEXT NOT NULL DEFAULT 'DONE',
        completed_at TEXT,
        updated_at TEXT NOT NULL,
        UNIQUE(log_date, routine_item_id),
        FOREIGN KEY (routine_item_id) REFERENCES ${DbTables.routineItems}(id) ON DELETE CASCADE,
        FOREIGN KEY (alarm_log_id) REFERENCES ${DbTables.alarmLogs}(id) ON DELETE SET NULL
      )
    ''');

    await txn.execute(
      'CREATE INDEX IF NOT EXISTS idx_routine_logs_alarm_status '
      'ON ${DbTables.routineLogs}(alarm_log_id, status)',
    );
    await txn.execute(
      'CREATE INDEX IF NOT EXISTS idx_routine_daily_logs_date_status '
      'ON ${DbTables.routineDailyLogs}(log_date DESC, status)',
    );

    final existingRoutines = await txn.query(DbTables.routines, limit: 1);
    if (existingRoutines.isEmpty) {
      final nowIso = DateTime.now().toIso8601String();
      final routineId = await txn.insert(DbTables.routines, {
        'name': 'Rutinitas Pagi Utama',
        'is_active': 1,
        'created_at': nowIso,
        'updated_at': nowIso,
      });

      const starterItems = <(String title, int duration, String icon)>[
        ('Minum 1 gelas air putih', 2, 'water'),
        ('Rapikan tempat tidur', 3, 'bed'),
        ('Stretching ringan 5 menit', 5, 'stretch'),
        ('Cuci muka & sikat gigi', 5, 'hygiene'),
        ('Tulis 3 prioritas hari ini', 4, 'note'),
      ];
      for (var i = 0; i < starterItems.length; i++) {
        final item = starterItems[i];
        await txn.insert(DbTables.routineItems, {
          'routine_id': routineId,
          'title': item.$1,
          'order_index': i,
          'is_enabled': 1,
          'duration_min': item.$2,
          'icon_code': item.$3,
          'created_at': nowIso,
        });
      }
    }
  }

  /// v9: Adds analytics-ready columns (`local_date`, `wake_hour`, `wake_minute`,
  /// `challenges_total`, `challenges_completed_count`, `routine_completion_percent`)
  /// and composite date/status index on `alarm_logs`, backfilling legacy rows.
  static Future<void> _migrateToV9(Transaction txn) async {
    await txn.execute(
      "ALTER TABLE ${DbTables.alarmLogs} ADD COLUMN local_date TEXT NOT NULL DEFAULT ''",
    );
    await txn.execute(
      'ALTER TABLE ${DbTables.alarmLogs} ADD COLUMN wake_hour INTEGER',
    );
    await txn.execute(
      'ALTER TABLE ${DbTables.alarmLogs} ADD COLUMN wake_minute INTEGER',
    );
    await txn.execute(
      'ALTER TABLE ${DbTables.alarmLogs} ADD COLUMN challenges_total INTEGER NOT NULL DEFAULT 0',
    );
    await txn.execute(
      'ALTER TABLE ${DbTables.alarmLogs} ADD COLUMN challenges_completed_count INTEGER NOT NULL DEFAULT 0',
    );
    await txn.execute(
      'ALTER TABLE ${DbTables.alarmLogs} ADD COLUMN routine_completion_percent INTEGER NOT NULL DEFAULT 0',
    );

    final legacyRows = await txn.query(
      DbTables.alarmLogs,
      columns: ['id', 'dismissed_at', 'fired_at', 'scheduled_at', 'created_at'],
    );
    for (final row in legacyRows) {
      final rawTs = (row['dismissed_at'] as String?) ??
          (row['fired_at'] as String?) ??
          (row['scheduled_at'] as String?) ??
          (row['created_at'] as String?) ??
          '';
      final parsed = DateTime.tryParse(rawTs);
      if (parsed != null) {
        final dateKey =
            '${parsed.year.toString().padLeft(4, '0')}-${parsed.month.toString().padLeft(2, '0')}-${parsed.day.toString().padLeft(2, '0')}';
        await txn.update(
          DbTables.alarmLogs,
          {
            'local_date': dateKey,
            'wake_hour': parsed.hour,
            'wake_minute': parsed.minute,
          },
          where: 'id = ?',
          whereArgs: [row['id']],
        );
      }
    }

    await txn.execute(
      'CREATE INDEX IF NOT EXISTS idx_alarm_logs_local_date_status '
      'ON ${DbTables.alarmLogs}(local_date DESC, final_status)',
    );
    await txn.execute(
      'CREATE INDEX IF NOT EXISTS idx_alarm_logs_emergency_created '
      'ON ${DbTables.alarmLogs}(emergency_stopped, created_at DESC)',
    );
  }

  /// v10: Extends `app_settings` with permission guide progress & audit
  /// timestamps, and introduces `permission_guide_states` to track granular
  /// local status for each Android permission (notifications, exact alarm,
  /// full-screen intent, battery optimization, camera, audio storage).
  static Future<void> _migrateToV10(Transaction txn) async {
    await txn.execute(
      'ALTER TABLE ${DbTables.appSettings} ADD COLUMN permission_guide_completed INTEGER NOT NULL DEFAULT 0',
    );
    await txn.execute(
      'ALTER TABLE ${DbTables.appSettings} ADD COLUMN permission_guide_step INTEGER NOT NULL DEFAULT 0',
    );
    await txn.execute(
      'ALTER TABLE ${DbTables.appSettings} ADD COLUMN permission_guide_completed_at TEXT',
    );
    await txn.execute(
      'ALTER TABLE ${DbTables.appSettings} ADD COLUMN last_permission_audit_at TEXT',
    );
    await txn.execute(
      'ALTER TABLE ${DbTables.appSettings} ADD COLUMN camera_permission_acknowledged INTEGER NOT NULL DEFAULT 0',
    );
    await txn.execute(
      'ALTER TABLE ${DbTables.appSettings} ADD COLUMN audio_storage_permission_acknowledged INTEGER NOT NULL DEFAULT 0',
    );

    await txn.execute('''
      CREATE TABLE IF NOT EXISTS ${DbTables.permissionGuideStates} (
        permission_key TEXT PRIMARY KEY,
        is_granted INTEGER NOT NULL DEFAULT 0,
        is_critical INTEGER NOT NULL DEFAULT 0,
        prompt_count INTEGER NOT NULL DEFAULT 0,
        last_checked_at TEXT NOT NULL,
        last_granted_at TEXT,
        last_denied_at TEXT,
        user_dismissed INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL
      )
    ''');

    await txn.execute(
      'CREATE INDEX IF NOT EXISTS idx_permission_guide_states_critical_granted '
      'ON ${DbTables.permissionGuideStates}(is_critical, is_granted)',
    );

    final nowIso = DateTime.now().toIso8601String();
    const initialPermissions = <(String key, int isCritical)>[
      ('NOTIFICATIONS', 1),
      ('EXACT_ALARM', 1),
      ('FULL_SCREEN_INTENT', 1),
      ('BATTERY_OPTIMIZATION', 0),
      ('CAMERA', 0),
      ('AUDIO_STORAGE', 0),
    ];

    for (final perm in initialPermissions) {
      await txn.insert(
        DbTables.permissionGuideStates,
        {
          'permission_key': perm.$1,
          'is_granted': 0,
          'is_critical': perm.$2,
          'prompt_count': 0,
          'last_checked_at': nowIso,
          'last_granted_at': null,
          'last_denied_at': null,
          'user_dismissed': 0,
          'updated_at': nowIso,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }
}
