class DbTables {
  static const String appSettings = 'app_settings';
  static const String alarms = 'alarms';
  static const String challenges = 'challenges';
  static const String alarmChallenges = 'alarm_challenges';
  static const String qrTargets = 'qr_targets';
  static const String photoTargets = 'photo_targets';
  static const String routines = 'routines';
  static const String routineItems = 'routine_items';
  static const String alarmLogs = 'alarm_logs';
  static const String routineLogs = 'routine_logs';
  static const String challengeAttempts = 'challenge_attempts';
  static const String challengeCombinationRuns = 'challenge_combination_runs';
  static const String challengeCombinationPresets =
      'challenge_combination_presets';
  static const String registeredQrLibrary = 'registered_qr_library';
  static const String routineDailyLogs = 'routine_daily_logs';
  static const String permissionGuideStates = 'permission_guide_states';

  static const List<String> all = [
    appSettings,
    alarms,
    challenges,
    alarmChallenges,
    qrTargets,
    photoTargets,
    routines,
    routineItems,
    alarmLogs,
    routineLogs,
    challengeAttempts,
    challengeCombinationRuns,
    challengeCombinationPresets,
    registeredQrLibrary,
    routineDailyLogs,
    permissionGuideStates,
  ];
}

class DbSchemaV1 {
  static const List<String> createTableStatements = [
    '''
    CREATE TABLE ${DbTables.appSettings} (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      default_snooze_minutes INTEGER NOT NULL DEFAULT 5,
      max_snooze_count INTEGER NOT NULL DEFAULT 3,
      gentle_wake_enabled INTEGER NOT NULL DEFAULT 1,
      safe_volume_limit INTEGER NOT NULL DEFAULT 80,
      theme_mode TEXT NOT NULL DEFAULT 'LIGHT',
      onboarding_completed INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE ${DbTables.alarms} (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      label TEXT NOT NULL DEFAULT '',
      hour INTEGER NOT NULL CHECK(hour >= 0 AND hour <= 23),
      minute INTEGER NOT NULL CHECK(minute >= 0 AND minute <= 59),
      days_of_week_json TEXT NOT NULL DEFAULT '[]',
      repeat_enabled INTEGER NOT NULL DEFAULT 0,
      enabled INTEGER NOT NULL DEFAULT 1,
      sound_source TEXT NOT NULL DEFAULT 'BUNDLED',
      sound_uri TEXT,
      vibration_pattern TEXT NOT NULL DEFAULT 'STANDARD',
      gentle_wake_enabled INTEGER NOT NULL DEFAULT 1,
      volume_start INTEGER NOT NULL DEFAULT 20 CHECK(volume_start >= 0 AND volume_start <= 100),
      volume_max INTEGER NOT NULL DEFAULT 80 CHECK(volume_max >= 0 AND volume_max <= 100),
      snooze_duration_min INTEGER NOT NULL DEFAULT 5 CHECK(snooze_duration_min >= 1),
      snooze_max INTEGER NOT NULL DEFAULT 3 CHECK(snooze_max >= 0),
      wakeup_check_delay_min INTEGER NOT NULL DEFAULT 0 CHECK(wakeup_check_delay_min >= 0),
      quick_alarm INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE ${DbTables.challenges} (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      code TEXT NOT NULL UNIQUE,
      name TEXT NOT NULL,
      description TEXT NOT NULL,
      supports_difficulty INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE ${DbTables.alarmChallenges} (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      alarm_id INTEGER NOT NULL,
      challenge_id INTEGER NOT NULL,
      difficulty TEXT NOT NULL DEFAULT 'MEDIUM',
      sequence_order INTEGER NOT NULL DEFAULT 1 CHECK(sequence_order >= 1),
      is_required INTEGER NOT NULL DEFAULT 1,
      config_json TEXT NOT NULL DEFAULT '{}',
      created_at TEXT NOT NULL,
      UNIQUE(alarm_id, sequence_order),
      FOREIGN KEY (alarm_id) REFERENCES ${DbTables.alarms}(id) ON DELETE CASCADE,
      FOREIGN KEY (challenge_id) REFERENCES ${DbTables.challenges}(id) ON DELETE RESTRICT
    )
    ''',
    '''
    CREATE TABLE ${DbTables.qrTargets} (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      alarm_id INTEGER NOT NULL,
      qr_value TEXT NOT NULL,
      label TEXT NOT NULL DEFAULT '',
      created_at TEXT NOT NULL,
      FOREIGN KEY (alarm_id) REFERENCES ${DbTables.alarms}(id) ON DELETE CASCADE
    )
    ''',
    '''
    CREATE TABLE ${DbTables.photoTargets} (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      alarm_id INTEGER NOT NULL,
      target_label TEXT NOT NULL,
      confidence_threshold REAL NOT NULL DEFAULT 0.65 CHECK(confidence_threshold >= 0.0 AND confidence_threshold <= 1.0),
      model_key TEXT NOT NULL DEFAULT 'mlkit_default',
      created_at TEXT NOT NULL,
      FOREIGN KEY (alarm_id) REFERENCES ${DbTables.alarms}(id) ON DELETE CASCADE
    )
    ''',
    '''
    CREATE TABLE ${DbTables.routines} (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL,
      is_active INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE ${DbTables.routineItems} (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      routine_id INTEGER NOT NULL,
      title TEXT NOT NULL,
      order_index INTEGER NOT NULL DEFAULT 0,
      is_enabled INTEGER NOT NULL DEFAULT 1,
      FOREIGN KEY (routine_id) REFERENCES ${DbTables.routines}(id) ON DELETE CASCADE
    )
    ''',
    '''
    CREATE TABLE ${DbTables.alarmLogs} (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      alarm_id INTEGER,
      scheduled_at TEXT NOT NULL,
      fired_at TEXT,
      dismissed_at TEXT,
      snooze_count INTEGER NOT NULL DEFAULT 0,
      challenge_completed INTEGER NOT NULL DEFAULT 0,
      challenge_attempts INTEGER NOT NULL DEFAULT 0,
      wakeup_check_passed INTEGER NOT NULL DEFAULT 0,
      emergency_stopped INTEGER NOT NULL DEFAULT 0,
      final_status TEXT NOT NULL DEFAULT 'SCHEDULED',
      created_at TEXT NOT NULL,
      FOREIGN KEY (alarm_id) REFERENCES ${DbTables.alarms}(id) ON DELETE SET NULL
    )
    ''',
    '''
    CREATE TABLE ${DbTables.routineLogs} (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      alarm_log_id INTEGER NOT NULL,
      routine_item_id INTEGER NOT NULL,
      completed_at TEXT,
      status TEXT NOT NULL DEFAULT 'DONE',
      FOREIGN KEY (alarm_log_id) REFERENCES ${DbTables.alarmLogs}(id) ON DELETE CASCADE,
      FOREIGN KEY (routine_item_id) REFERENCES ${DbTables.routineItems}(id) ON DELETE CASCADE
    )
    ''',
    '''
    CREATE TABLE ${DbTables.challengeAttempts} (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      alarm_log_id INTEGER NOT NULL,
      challenge_id INTEGER NOT NULL,
      started_at TEXT NOT NULL,
      completed_at TEXT,
      success INTEGER NOT NULL DEFAULT 0,
      attempt_no INTEGER NOT NULL DEFAULT 1,
      error_type TEXT,
      FOREIGN KEY (alarm_log_id) REFERENCES ${DbTables.alarmLogs}(id) ON DELETE CASCADE,
      FOREIGN KEY (challenge_id) REFERENCES ${DbTables.challenges}(id) ON DELETE RESTRICT
    )
    ''',
  ];

  static const List<String> createIndexStatements = [
    'CREATE INDEX idx_alarms_enabled ON ${DbTables.alarms}(enabled, hour, minute)',
    'CREATE INDEX idx_alarms_quick ON ${DbTables.alarms}(quick_alarm)',
    'CREATE INDEX idx_alarm_challenges_alarm_order ON ${DbTables.alarmChallenges}(alarm_id, sequence_order)',
    'CREATE INDEX idx_qr_targets_alarm ON ${DbTables.qrTargets}(alarm_id)',
    'CREATE INDEX idx_photo_targets_alarm ON ${DbTables.photoTargets}(alarm_id)',
    'CREATE INDEX idx_routine_items_routine ON ${DbTables.routineItems}(routine_id, order_index)',
    'CREATE INDEX idx_alarm_logs_alarm_created ON ${DbTables.alarmLogs}(alarm_id, created_at)',
    'CREATE INDEX idx_challenge_attempts_log ON ${DbTables.challengeAttempts}(alarm_log_id)',
  ];

  static List<Map<String, Object?>> defaultChallengesSeed(String isoNow) => [
        {
          'code': 'MATH',
          'name': 'Math Challenge',
          'description': 'Selesaikan soal matematika untuk mematikan alarm.',
          'supports_difficulty': 1,
          'created_at': isoNow,
        },
        {
          'code': 'MEMORY',
          'name': 'Memory Challenge',
          'description': 'Ingat urutan angka atau warna yang ditampilkan.',
          'supports_difficulty': 1,
          'created_at': isoNow,
        },
        {
          'code': 'PUZZLE',
          'name': 'Puzzle Challenge',
          'description': 'Susun potongan puzzle sederhana dengan benar.',
          'supports_difficulty': 1,
          'created_at': isoNow,
        },
        {
          'code': 'TYPING',
          'name': 'Typing Challenge',
          'description': 'Ketik ulang kalimat motivasi dengan tepat.',
          'supports_difficulty': 1,
          'created_at': isoNow,
        },
        {
          'code': 'QR',
          'name': 'QR Challenge',
          'description': 'Pindai QR Code yang sudah didaftarkan sebelumnya.',
          'supports_difficulty': 0,
          'created_at': isoNow,
        },
        {
          'code': 'PHOTO',
          'name': 'Photo Challenge',
          'description':
              'Foto objek tertentu dengan pengenalan gambar lokal.',
          'supports_difficulty': 0,
          'created_at': isoNow,
        },
      ];
}
