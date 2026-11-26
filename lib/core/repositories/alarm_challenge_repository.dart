import 'dart:convert';

import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';

class ChallengeCatalogEntry {
  const ChallengeCatalogEntry({
    required this.id,
    required this.type,
    required this.name,
    required this.description,
    required this.supportsDifficulty,
  });

  final int id;
  final ChallengeType type;
  final String name;
  final String description;
  final bool supportsDifficulty;

  factory ChallengeCatalogEntry.fromDbMap(Map<String, Object?> row) {
    return ChallengeCatalogEntry(
      id: row['id'] as int,
      type: ChallengeType.fromCode(row['code'] as String? ?? 'MATH'),
      name: row['name'] as String? ?? '',
      description: row['description'] as String? ?? '',
      supportsDifficulty: (row['supports_difficulty'] as int? ?? 1) == 1,
    );
  }
}

class ChallengeAttemptRecord {
  const ChallengeAttemptRecord({
    this.id = 0,
    required this.alarmLogId,
    required this.challengeType,
    this.alarmChallengeId,
    this.difficulty = ChallengeDifficulty.medium,
    required this.startedAt,
    this.completedAt,
    this.success = false,
    this.attemptNo = 1,
    this.durationMs = 0,
    this.errorType,
  });

  final int id;
  final int alarmLogId;
  final ChallengeType challengeType;
  final int? alarmChallengeId;
  final ChallengeDifficulty difficulty;
  final DateTime startedAt;
  final DateTime? completedAt;
  final bool success;
  final int attemptNo;
  final int durationMs;
  final String? errorType;

  ChallengeAttemptRecord copyWith({
    int? id,
    int? alarmLogId,
    ChallengeType? challengeType,
    int? alarmChallengeId,
    ChallengeDifficulty? difficulty,
    DateTime? startedAt,
    DateTime? completedAt,
    bool? success,
    int? attemptNo,
    int? durationMs,
    String? errorType,
  }) {
    return ChallengeAttemptRecord(
      id: id ?? this.id,
      alarmLogId: alarmLogId ?? this.alarmLogId,
      challengeType: challengeType ?? this.challengeType,
      alarmChallengeId: alarmChallengeId ?? this.alarmChallengeId,
      difficulty: difficulty ?? this.difficulty,
      startedAt: startedAt ?? this.startedAt,
      completedAt: completedAt ?? this.completedAt,
      success: success ?? this.success,
      attemptNo: attemptNo ?? this.attemptNo,
      durationMs: durationMs ?? this.durationMs,
      errorType: errorType ?? this.errorType,
    );
  }
}

/// Abstract contract for managing per-alarm challenge settings across
/// SQLite (Android) and in-memory mock (web preview / tests).
abstract class AlarmChallengeSettingsRepository {
  Future<List<ChallengeCatalogEntry>> fetchCatalog();
  Future<List<AlarmChallengeConfig>> fetchForAlarm(int alarmId);
  Future<List<AlarmChallengeConfig>> replaceForAlarm(
    int alarmId,
    List<AlarmChallengeConfig> configs,
  );
  Future<List<AlarmChallengeConfig>> addChallengeToAlarm(
    int alarmId,
    AlarmChallengeConfig config,
  );
  Future<List<AlarmChallengeConfig>> updateChallengeConfig(
    int alarmId,
    AlarmChallengeConfig updated,
  );
  Future<List<AlarmChallengeConfig>> removeChallengeFromAlarm(
    int alarmId,
    int alarmChallengeId,
  );
  Future<List<AlarmChallengeConfig>> reorderChallengesForAlarm(
    int alarmId,
    List<int> orderedAlarmChallengeIds,
  );
  Future<void> deleteForAlarm(int alarmId);
}

/// SQLite repository for alarm challenge catalog, per-alarm challenge settings,
/// and challenge attempt logs.
class SqliteAlarmChallengeRepository implements AlarmChallengeSettingsRepository {
  const SqliteAlarmChallengeRepository({required this.database});

  final WakeQuestDatabase database;

  @override
  Future<List<ChallengeCatalogEntry>> fetchCatalog() async {
    final db = await database.open();
    final rows = await db.query(DbTables.challenges, orderBy: 'id ASC');
    return rows.map(ChallengeCatalogEntry.fromDbMap).toList(growable: false);
  }

  Future<int> resolveChallengeId(ChallengeType type) async {
    final db = await database.open();
    final rows = await db.query(
      DbTables.challenges,
      columns: ['id'],
      where: 'code = ?',
      whereArgs: [type.code],
      limit: 1,
    );
    if (rows.isNotEmpty) {
      return rows.first['id'] as int;
    }
    return db.insert(DbTables.challenges, {
      'code': type.code,
      'name': type.title,
      'description': type.description,
      'supports_difficulty': type.supportsDifficulty ? 1 : 0,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  @override
  Future<List<AlarmChallengeConfig>> fetchForAlarm(int alarmId) async {
    final db = await database.open();
    final rows = await db.rawQuery('''
      SELECT ac.id, ac.difficulty, ac.sequence_order, ac.is_required,
             ac.config_json, ac.time_limit_sec, ac.max_attempts, c.code
      FROM ${DbTables.alarmChallenges} ac
      INNER JOIN ${DbTables.challenges} c ON c.id = ac.challenge_id
      WHERE ac.alarm_id = ?
      ORDER BY ac.sequence_order ASC, ac.id ASC
    ''', [alarmId]);

    return rows.map((row) {
      final rawConfig = row['config_json'] as String? ?? '{}';
      Map<String, dynamic> decoded;
      try {
        final parsed = jsonDecode(rawConfig);
        decoded = parsed is Map<String, dynamic>
            ? Map<String, dynamic>.from(parsed)
            : <String, dynamic>{};
      } catch (_) {
        decoded = <String, dynamic>{};
      }
      final timeLimit = row['time_limit_sec'] as int? ?? 0;
      final maxAttempts = row['max_attempts'] as int? ?? 0;
      if (timeLimit > 0) decoded['timeLimitSec'] = timeLimit;
      if (maxAttempts > 0) decoded['maxAttempts'] = maxAttempts;

      return AlarmChallengeConfig(
        id: row['id'] as int,
        type: ChallengeType.fromCode(row['code'] as String? ?? 'MATH'),
        difficulty: ChallengeDifficulty.fromCode(
          row['difficulty'] as String? ?? 'MEDIUM',
        ),
        sequenceOrder: row['sequence_order'] as int? ?? 1,
        isRequired: (row['is_required'] as int? ?? 1) == 1,
        config: decoded,
      );
    }).toList(growable: false);
  }

  /// Atomically replaces all challenge configurations for [alarmId], normalizing
  /// `sequence_order` to `1..n` and respecting the `UNIQUE(alarm_id, sequence_order)` constraint.
  @override
  Future<List<AlarmChallengeConfig>> replaceForAlarm(
    int alarmId,
    List<AlarmChallengeConfig> configs,
  ) async {
    final db = await database.open();
    final nowIso = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      await txn.delete(
        DbTables.alarmChallenges,
        where: 'alarm_id = ?',
        whereArgs: [alarmId],
      );

      for (var i = 0; i < configs.length; i++) {
        final item = configs[i];
        final rows = await txn.query(
          DbTables.challenges,
          columns: ['id'],
          where: 'code = ?',
          whereArgs: [item.type.code],
          limit: 1,
        );
        final challengeId = rows.isNotEmpty
            ? rows.first['id'] as int
            : await txn.insert(DbTables.challenges, {
                'code': item.type.code,
                'name': item.type.title,
                'description': item.type.description,
                'supports_difficulty': item.type.supportsDifficulty ? 1 : 0,
                'created_at': nowIso,
              });

        final timeLimitSec = (item.config['timeLimitSec'] as num?)?.toInt() ?? 0;
        final maxAttempts = (item.config['maxAttempts'] as num?)?.toInt() ?? 0;

        await txn.insert(DbTables.alarmChallenges, {
          'alarm_id': alarmId,
          'challenge_id': challengeId,
          'difficulty': item.difficulty.code,
          'sequence_order': i + 1,
          'is_required': item.isRequired ? 1 : 0,
          'config_json': jsonEncode(item.config),
          'time_limit_sec': timeLimitSec.clamp(0, 600),
          'max_attempts': maxAttempts.clamp(0, 99),
          'created_at': nowIso,
          'updated_at': nowIso,
        });
      }
    });

    return fetchForAlarm(alarmId);
  }

  @override
  Future<List<AlarmChallengeConfig>> addChallengeToAlarm(
    int alarmId,
    AlarmChallengeConfig config,
  ) async {
    final existing = await fetchForAlarm(alarmId);
    return replaceForAlarm(alarmId, [...existing, config]);
  }

  @override
  Future<List<AlarmChallengeConfig>> updateChallengeConfig(
    int alarmId,
    AlarmChallengeConfig updated,
  ) async {
    final existing = await fetchForAlarm(alarmId);
    final next = existing.map((item) {
      if (item.id == updated.id) {
        return updated.copyWith(sequenceOrder: item.sequenceOrder);
      }
      return item;
    }).toList(growable: false);
    return replaceForAlarm(alarmId, next);
  }

  @override
  Future<List<AlarmChallengeConfig>> removeChallengeFromAlarm(
    int alarmId,
    int alarmChallengeId,
  ) async {
    final existing = await fetchForAlarm(alarmId);
    final next = existing
        .where((item) => item.id != alarmChallengeId)
        .toList(growable: false);
    return replaceForAlarm(alarmId, next);
  }

  @override
  Future<List<AlarmChallengeConfig>> reorderChallengesForAlarm(
    int alarmId,
    List<int> orderedAlarmChallengeIds,
  ) async {
    final existing = await fetchForAlarm(alarmId);
    final byId = <int, AlarmChallengeConfig>{
      for (final item in existing) item.id: item,
    };
    final reordered = <AlarmChallengeConfig>[];
    for (final id in orderedAlarmChallengeIds) {
      final found = byId.remove(id);
      if (found != null) {
        reordered.add(found);
      }
    }
    // Preserve any remaining challenges in their original relative order
    for (final item in existing) {
      if (byId.containsKey(item.id)) {
        reordered.add(item);
      }
    }
    return replaceForAlarm(alarmId, reordered);
  }

  @override
  Future<void> deleteForAlarm(int alarmId) async {
    final db = await database.open();
    await db.delete(
      DbTables.alarmChallenges,
      where: 'alarm_id = ?',
      whereArgs: [alarmId],
    );
  }

  Future<ChallengeAttemptRecord> insertAttempt(
    ChallengeAttemptRecord attempt,
  ) async {
    final db = await database.open();
    final challengeId = await resolveChallengeId(attempt.challengeType);
    final id = await db.insert(DbTables.challengeAttempts, {
      'alarm_log_id': attempt.alarmLogId,
      'challenge_id': challengeId,
      'alarm_challenge_id': attempt.alarmChallengeId,
      'difficulty': attempt.difficulty.code,
      'started_at': attempt.startedAt.toIso8601String(),
      'completed_at': attempt.completedAt?.toIso8601String(),
      'success': attempt.success ? 1 : 0,
      'attempt_no': attempt.attemptNo,
      'duration_ms': attempt.durationMs < 0 ? 0 : attempt.durationMs,
      'error_type': attempt.errorType,
    });
    return attempt.copyWith(id: id);
  }

  Future<List<ChallengeAttemptRecord>> fetchAttemptsByLogId(
    int alarmLogId,
  ) async {
    final db = await database.open();
    final rows = await db.rawQuery('''
      SELECT ca.id, ca.alarm_log_id, ca.alarm_challenge_id, ca.difficulty,
             ca.started_at, ca.completed_at, ca.success, ca.attempt_no,
             ca.duration_ms, ca.error_type, c.code
      FROM ${DbTables.challengeAttempts} ca
      INNER JOIN ${DbTables.challenges} c ON c.id = ca.challenge_id
      WHERE ca.alarm_log_id = ?
      ORDER BY ca.id ASC
    ''', [alarmLogId]);

    return rows.map((row) {
      final completedRaw = row['completed_at'] as String?;
      return ChallengeAttemptRecord(
        id: row['id'] as int,
        alarmLogId: row['alarm_log_id'] as int,
        challengeType: ChallengeType.fromCode(row['code'] as String? ?? 'MATH'),
        alarmChallengeId: row['alarm_challenge_id'] as int?,
        difficulty: ChallengeDifficulty.fromCode(
          row['difficulty'] as String? ?? 'MEDIUM',
        ),
        startedAt: DateTime.parse(row['started_at'] as String),
        completedAt:
            completedRaw != null ? DateTime.tryParse(completedRaw) : null,
        success: (row['success'] as int? ?? 0) == 1,
        attemptNo: row['attempt_no'] as int? ?? 1,
        durationMs: row['duration_ms'] as int? ?? 0,
        errorType: row['error_type'] as String?,
      );
    }).toList(growable: false);
  }
}
