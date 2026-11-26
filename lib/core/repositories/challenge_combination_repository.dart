import 'dart:convert';

import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/repositories/alarm_challenge_repository.dart';

class ChallengeCombinationPreset {
  const ChallengeCombinationPreset({
    required this.id,
    required this.name,
    required this.description,
    required this.items,
    required this.isBuiltin,
    required this.createdAt,
  });

  final int id;
  final String name;
  final String description;
  final List<AlarmChallengeConfig> items;
  final bool isBuiltin;
  final DateTime createdAt;
}

class AlarmChallengeCombination {
  const AlarmChallengeCombination({
    required this.alarmId,
    required this.items,
  });

  final int alarmId;
  final List<AlarmChallengeConfig> items;

  int get totalCount => items.length;
  int get requiredCount => items.where((c) => c.isRequired).length;
  int get optionalCount => items.where((c) => !c.isRequired).length;
  bool get isEmpty => items.isEmpty;

  int get estimatedSeconds {
    var total = 0;
    for (final item in items) {
      final base = switch (item.type) {
        ChallengeType.math => 20,
        ChallengeType.memory => 25,
        ChallengeType.typing => 30,
        ChallengeType.puzzle => 40,
        ChallengeType.qr => 20,
        ChallengeType.photo => 25,
      };
      final mult = switch (item.difficulty) {
        ChallengeDifficulty.easy => 1.0,
        ChallengeDifficulty.medium => 1.35,
        ChallengeDifficulty.hard => 1.8,
      };
      total += (base * mult).round();
    }
    return total;
  }
}

/// SQLite repository dedicated to saving, loading, and applying multi-challenge
/// combinations per alarm as well as local offline combination presets.
class SqliteChallengeCombinationRepository {
  SqliteChallengeCombinationRepository({
    required this.database,
    SqliteAlarmChallengeRepository? challengeRepository,
  }) : _challengeRepository = challengeRepository ??
            SqliteAlarmChallengeRepository(database: database);

  final WakeQuestDatabase database;
  final SqliteAlarmChallengeRepository _challengeRepository;

  Future<AlarmChallengeCombination> fetchCombinationForAlarm(
    int alarmId,
  ) async {
    final items = await _challengeRepository.fetchForAlarm(alarmId);
    return AlarmChallengeCombination(alarmId: alarmId, items: items);
  }

  /// Atomically saves [challenges] in exact order for [alarmId] and refreshes
  /// `alarms.updated_at`.
  Future<AlarmChallengeCombination> saveCombinationForAlarm(
    int alarmId,
    List<AlarmChallengeConfig> challenges,
  ) async {
    final saved = await _challengeRepository.replaceForAlarm(
      alarmId,
      challenges,
    );
    final db = await database.open();
    await db.update(
      DbTables.alarms,
      {'updated_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [alarmId],
    );
    return AlarmChallengeCombination(alarmId: alarmId, items: saved);
  }

  Future<List<ChallengeCombinationPreset>> fetchPresets() async {
    final db = await database.open();
    final rows = await db.query(
      DbTables.challengeCombinationPresets,
      orderBy: 'is_builtin DESC, id ASC',
    );
    return rows.map(_presetFromRow).toList(growable: false);
  }

  Future<ChallengeCombinationPreset?> fetchPresetById(int presetId) async {
    final db = await database.open();
    final rows = await db.query(
      DbTables.challengeCombinationPresets,
      where: 'id = ?',
      whereArgs: [presetId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _presetFromRow(rows.first);
  }

  Future<ChallengeCombinationPreset> saveCustomPreset({
    required String name,
    String description = '',
    required List<AlarmChallengeConfig> items,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError('Nama preset kombinasi tidak boleh kosong.');
    }

    final db = await database.open();
    final nowIso = DateTime.now().toIso8601String();
    final encoded = jsonEncode(
      items
          .map(
            (c) => <String, Object?>{
              'code': c.type.code,
              'difficulty': c.difficulty.code,
              'isRequired': c.isRequired,
              'config': c.config,
            },
          )
          .toList(growable: false),
    );

    final existing = await db.query(
      DbTables.challengeCombinationPresets,
      where: 'name = ?',
      whereArgs: [trimmedName],
      limit: 1,
    );
    int id;
    if (existing.isNotEmpty) {
      id = existing.first['id'] as int;
      await db.update(
        DbTables.challengeCombinationPresets,
        {
          'description': description.trim(),
          'items_json': encoded,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
    } else {
      id = await db.insert(DbTables.challengeCombinationPresets, {
        'name': trimmedName,
        'description': description.trim(),
        'items_json': encoded,
        'is_builtin': 0,
        'created_at': nowIso,
      });
    }

    return (await fetchPresetById(id))!;
  }

  Future<AlarmChallengeCombination?> applyPresetToAlarm({
    required int alarmId,
    required int presetId,
  }) async {
    final preset = await fetchPresetById(presetId);
    if (preset == null) return null;
    return saveCombinationForAlarm(alarmId, preset.items);
  }

  Future<bool> deleteCustomPreset(int presetId) async {
    final db = await database.open();
    final deleted = await db.delete(
      DbTables.challengeCombinationPresets,
      where: 'id = ? AND is_builtin = 0',
      whereArgs: [presetId],
    );
    return deleted > 0;
  }

  ChallengeCombinationPreset _presetFromRow(Map<String, Object?> row) {
    final rawItems = row['items_json'] as String? ?? '[]';
    final decoded = <AlarmChallengeConfig>[];
    try {
      final list = jsonDecode(rawItems);
      if (list is List) {
        for (var i = 0; i < list.length; i++) {
          final entry = list[i];
          if (entry is Map) {
            final configRaw = entry['config'];
            decoded.add(
              AlarmChallengeConfig(
                id: 0,
                type: ChallengeType.fromCode(
                  entry['code'] as String? ?? 'MATH',
                ),
                difficulty: ChallengeDifficulty.fromCode(
                  entry['difficulty'] as String? ?? 'MEDIUM',
                ),
                sequenceOrder: i + 1,
                isRequired: entry['isRequired'] as bool? ?? true,
                config: configRaw is Map
                    ? Map<String, dynamic>.from(configRaw)
                    : const <String, dynamic>{},
              ),
            );
          }
        }
      }
    } catch (_) {
      // Ignore malformed JSON gracefully.
    }

    return ChallengeCombinationPreset(
      id: row['id'] as int,
      name: row['name'] as String? ?? '',
      description: row['description'] as String? ?? '',
      items: List<AlarmChallengeConfig>.unmodifiable(decoded),
      isBuiltin: (row['is_builtin'] as int? ?? 0) == 1,
      createdAt: DateTime.tryParse(row['created_at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}
