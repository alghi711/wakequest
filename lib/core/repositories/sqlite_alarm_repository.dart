import 'dart:async';
import 'dart:convert';

import 'package:sqflite/sqflite.dart';
import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/repositories/alarm_repository.dart';
import 'package:wakequest/core/services/alarm_scheduler_port.dart';
import 'package:wakequest/core/services/next_alarm_calculator.dart';

class SqliteAlarmRepository extends AlarmRepository {
  SqliteAlarmRepository({
    required this.database,
    this.scheduler = const NoopAlarmScheduler(),
  });

  final WakeQuestDatabase database;
  final AlarmSchedulerPort scheduler;
  final List<Alarm> _cache = <Alarm>[];
  bool _initialized = false;
  Future<void> _writeQueue = Future<void>.value();

  bool get isInitialized => _initialized;

  Future<void> initialize() async {
    await fetchAllAlarms();
    _initialized = true;
  }

  /// Waits for any queued background persistence operations to complete.
  Future<void> flush() => _writeQueue;

  Future<T> _enqueue<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _writeQueue = _writeQueue.then((_) async {
      try {
        final result = await action();
        completer.complete(result);
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  @override
  List<Alarm> get alarms {
    final sorted = List<Alarm>.from(_cache)
      ..sort((a, b) {
        final timeA = a.hour * 60 + a.minute;
        final timeB = b.hour * 60 + b.minute;
        if (timeA != timeB) return timeA.compareTo(timeB);
        return a.id.compareTo(b.id);
      });
    return List.unmodifiable(sorted);
  }

  @override
  Alarm? getById(int id) {
    for (final alarm in _cache) {
      if (alarm.id == id) return alarm;
    }
    return null;
  }

  Future<List<Alarm>> fetchAllAlarms() async {
    final db = await database.open();
    final alarmRows = await db.query(
      DbTables.alarms,
      orderBy: 'hour ASC, minute ASC, id ASC',
    );

    final challengeRows = await db.rawQuery('''
      SELECT
        ac.id,
        ac.alarm_id,
        ac.difficulty,
        ac.sequence_order,
        ac.is_required,
        ac.config_json,
        c.code AS challenge_code
      FROM ${DbTables.alarmChallenges} ac
      INNER JOIN ${DbTables.challenges} c ON c.id = ac.challenge_id
      ORDER BY ac.alarm_id ASC, ac.sequence_order ASC, ac.id ASC
    ''');

    final challengesByAlarm = <int, List<AlarmChallengeConfig>>{};
    for (final row in challengeRows) {
      final alarmId = row['alarm_id'] as int;
      final configRaw = row['config_json'] as String? ?? '{}';
      Map<String, dynamic> configMap = const <String, dynamic>{};
      try {
        final decoded = jsonDecode(configRaw);
        if (decoded is Map<String, dynamic>) {
          configMap = decoded;
        }
      } catch (_) {
        configMap = const <String, dynamic>{};
      }

      challengesByAlarm.putIfAbsent(alarmId, () => <AlarmChallengeConfig>[]).add(
            AlarmChallengeConfig(
              id: row['id'] as int,
              type: ChallengeType.fromCode(row['challenge_code'] as String),
              difficulty: ChallengeDifficulty.fromCode(
                row['difficulty'] as String? ?? 'MEDIUM',
              ),
              sequenceOrder: row['sequence_order'] as int? ?? 1,
              isRequired: (row['is_required'] as int? ?? 1) == 1,
              config: configMap,
            ),
          );
    }

    final loaded = alarmRows.map((row) {
      final id = row['id'] as int;
      return _alarmFromDbRow(
        row,
        challengesByAlarm[id] ?? const <AlarmChallengeConfig>[],
      );
    }).toList(growable: false);

    _cache
      ..clear()
      ..addAll(loaded);
    notifyListeners();
    return List.unmodifiable(loaded);
  }

  Future<Alarm?> fetchNextActiveAlarm([DateTime? reference]) async {
    final result = await queryNextActiveAlarm(reference);
    return result?.alarm;
  }

  /// Queries only enabled alarms directly via indexed SQLite filter (`enabled = 1`),
  /// attaches their ordered challenges, and computes the soonest upcoming alarm.
  Future<NextActiveAlarmResult?> queryNextActiveAlarm([
    DateTime? reference,
  ]) async {
    final enabledAlarms = await fetchEnabledAlarms();
    final now = reference ?? DateTime.now();
    return NextAlarmCalculator.findNextActive(enabledAlarms, now);
  }

  /// Direct SQLite query returning only active (`enabled = 1`) alarms with challenges.
  Future<List<Alarm>> fetchEnabledAlarms() async {
    final db = await database.open();
    final alarmRows = await db.query(
      DbTables.alarms,
      where: 'enabled = ?',
      whereArgs: [1],
      orderBy: 'hour ASC, minute ASC, id ASC',
    );
    if (alarmRows.isEmpty) return const <Alarm>[];

    final ids = alarmRows.map((r) => r['id'] as int).toList(growable: false);
    final placeholders = List.filled(ids.length, '?').join(',');
    final challengeRows = await db.rawQuery('''
      SELECT
        ac.id,
        ac.alarm_id,
        ac.difficulty,
        ac.sequence_order,
        ac.is_required,
        ac.config_json,
        c.code AS challenge_code
      FROM ${DbTables.alarmChallenges} ac
      INNER JOIN ${DbTables.challenges} c ON c.id = ac.challenge_id
      WHERE ac.alarm_id IN ($placeholders)
      ORDER BY ac.alarm_id ASC, ac.sequence_order ASC, ac.id ASC
    ''', ids);

    final challengesByAlarm = _groupChallenges(challengeRows);
    return alarmRows
        .map(
          (row) => _alarmFromDbRow(
            row,
            challengesByAlarm[row['id'] as int] ?? const <AlarmChallengeConfig>[],
          ),
        )
        .toList(growable: false);
  }

  Map<int, List<AlarmChallengeConfig>> _groupChallenges(
    List<Map<String, Object?>> challengeRows,
  ) {
    final challengesByAlarm = <int, List<AlarmChallengeConfig>>{};
    for (final row in challengeRows) {
      final alarmId = row['alarm_id'] as int;
      final configRaw = row['config_json'] as String? ?? '{}';
      Map<String, dynamic> configMap = const <String, dynamic>{};
      try {
        final decoded = jsonDecode(configRaw);
        if (decoded is Map<String, dynamic>) {
          configMap = decoded;
        }
      } catch (_) {
        configMap = const <String, dynamic>{};
      }

      challengesByAlarm.putIfAbsent(alarmId, () => <AlarmChallengeConfig>[]).add(
            AlarmChallengeConfig(
              id: row['id'] as int,
              type: ChallengeType.fromCode(row['challenge_code'] as String),
              difficulty: ChallengeDifficulty.fromCode(
                row['difficulty'] as String? ?? 'MEDIUM',
              ),
              sequenceOrder: row['sequence_order'] as int? ?? 1,
              isRequired: (row['is_required'] as int? ?? 1) == 1,
              config: configMap,
            ),
          );
    }
    return challengesByAlarm;
  }

  Future<Alarm> createAlarmAsync(Alarm alarm) {
    return _enqueue(() async {
      final db = await database.open();
      final now = DateTime.now();
      late final int newId;

      await db.transaction((txn) async {
        newId = await txn.insert(
          DbTables.alarms,
          _alarmToDbRow(
            alarm.copyWith(createdAt: now, updatedAt: now),
            includeId: false,
          ),
        );
        await _replaceAlarmChallenges(txn, newId, alarm.challenges, now);
      });

      final saved = alarm.copyWith(id: newId, createdAt: now, updatedAt: now);
      _upsertCache(saved);
      if (saved.enabled) {
        await scheduler.scheduleAlarm(saved);
      } else {
        await scheduler.cancelAlarm(saved.id);
      }
      notifyListeners();
      return saved;
    });
  }

  Future<Alarm> updateAlarmAsync(Alarm alarm) {
    return _enqueue(() async {
      final db = await database.open();
      final now = DateTime.now();
      final updated = alarm.copyWith(updatedAt: now);

      await db.transaction((txn) async {
        await txn.update(
          DbTables.alarms,
          _alarmToDbRow(updated, includeId: false),
          where: 'id = ?',
          whereArgs: [alarm.id],
        );
        await _replaceAlarmChallenges(txn, alarm.id, updated.challenges, now);
      });

      _upsertCache(updated);
      if (updated.enabled) {
        await scheduler.scheduleAlarm(updated);
      } else {
        await scheduler.cancelAlarm(updated.id);
      }
      notifyListeners();
      return updated;
    });
  }

  Future<Alarm?> toggleAlarmAsync(int id, bool enabled) {
    return _enqueue(() async {
      final db = await database.open();
      final now = DateTime.now();
      final affected = await db.update(
        DbTables.alarms,
        {
          'enabled': enabled ? 1 : 0,
          'updated_at': now.toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      if (affected == 0) return null;

      Alarm? updated;
      final idx = _cache.indexWhere((a) => a.id == id);
      if (idx != -1) {
        updated = _cache[idx].copyWith(enabled: enabled, updatedAt: now);
        _cache[idx] = updated;
      } else {
        await fetchAllAlarms();
        updated = getById(id);
      }

      if (updated != null) {
        if (enabled) {
          await scheduler.scheduleAlarm(updated);
        } else {
          await scheduler.cancelAlarm(id);
        }
      }
      notifyListeners();
      return updated;
    });
  }

  Future<bool> deleteAlarmAsync(int id) {
    return _enqueue(() async {
      final db = await database.open();
      final deletedRows = await db.transaction((txn) async {
        return txn.delete(
          DbTables.alarms,
          where: 'id = ?',
          whereArgs: [id],
        );
      });

      if (deletedRows == 0) {
        return false;
      }

      _cache.removeWhere((a) => a.id == id);
      await scheduler.cancelAlarm(id);
      notifyListeners();
      return true;
    });
  }

  Future<void> restoreAlarmAsync(Alarm alarm) {
    return _enqueue(() async {
      final db = await database.open();
      final now = DateTime.now();
      await db.transaction((txn) async {
        await txn.insert(
          DbTables.alarms,
          _alarmToDbRow(alarm, includeId: alarm.id > 0),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        await _replaceAlarmChallenges(txn, alarm.id, alarm.challenges, now);
      });
      _upsertCache(alarm);
      if (alarm.enabled) {
        await scheduler.scheduleAlarm(alarm);
      }
      notifyListeners();
    });
  }

  @override
  void toggleAlarm(int id, bool enabled) {
    final idx = _cache.indexWhere((a) => a.id == id);
    if (idx != -1) {
      _cache[idx] = _cache[idx].copyWith(
        enabled: enabled,
        updatedAt: DateTime.now(),
      );
      notifyListeners();
    }
    unawaited(toggleAlarmAsync(id, enabled));
  }

  @override
  Alarm addAlarm(Alarm alarm) {
    final now = DateTime.now();
    final tempId = _cache.isEmpty
        ? 1
        : _cache.map((a) => a.id).reduce((a, b) => a > b ? a : b) + 1;
    final optimistic = alarm.copyWith(
      id: tempId,
      createdAt: now,
      updatedAt: now,
    );
    _cache.add(optimistic);
    notifyListeners();

    unawaited(_enqueue(() async {
      final db = await database.open();
      late final int persistedId;
      await db.transaction((txn) async {
        persistedId = await txn.insert(
          DbTables.alarms,
          _alarmToDbRow(optimistic, includeId: false),
        );
        await _replaceAlarmChallenges(txn, persistedId, alarm.challenges, now);
      });
      final idx = _cache.indexWhere((a) => a.id == tempId);
      if (idx != -1) {
        _cache[idx] = optimistic.copyWith(id: persistedId);
        notifyListeners();
      }
    }));

    return optimistic;
  }

  @override
  Alarm? duplicateAlarm(int id) {
    final source = getById(id);
    if (source == null) return null;
    final copyLabel = source.label.trim().isEmpty
        ? 'Salinan Alarm'
        : '${source.label.trim()} (Salinan)';
    return addAlarm(
      source.copyWith(
        label: copyLabel,
        quickAlarm: false,
        enabled: true,
      ),
    );
  }

  @override
  void updateAlarm(Alarm alarm) {
    final updated = alarm.copyWith(updatedAt: DateTime.now());
    _upsertCache(updated);
    notifyListeners();
    unawaited(updateAlarmAsync(updated));
  }

  @override
  void deleteAlarm(int id) {
    _cache.removeWhere((a) => a.id == id);
    notifyListeners();
    unawaited(deleteAlarmAsync(id));
  }

  @override
  void restoreAlarm(Alarm alarm) {
    _upsertCache(alarm);
    notifyListeners();
    unawaited(restoreAlarmAsync(alarm));
  }

  void _upsertCache(Alarm alarm) {
    final idx = _cache.indexWhere((a) => a.id == alarm.id);
    if (idx == -1) {
      _cache.add(alarm);
    } else {
      _cache[idx] = alarm;
    }
  }

  Future<void> _replaceAlarmChallenges(
    Transaction txn,
    int alarmId,
    List<AlarmChallengeConfig> challenges,
    DateTime now,
  ) async {
    await txn.delete(
      DbTables.alarmChallenges,
      where: 'alarm_id = ?',
      whereArgs: [alarmId],
    );

    if (challenges.isEmpty) return;

    final lookupRows = await txn.query(DbTables.challenges);
    final codeToId = <String, int>{
      for (final row in lookupRows) row['code'] as String: row['id'] as int,
    };

    for (var i = 0; i < challenges.length; i++) {
      final ch = challenges[i];
      final challengeId = codeToId[ch.type.code];
      if (challengeId == null) continue;

      await txn.insert(DbTables.alarmChallenges, {
        'alarm_id': alarmId,
        'challenge_id': challengeId,
        'difficulty': ch.difficulty.code,
        'sequence_order': i + 1,
        'is_required': ch.isRequired ? 1 : 0,
        'config_json': jsonEncode(ch.config),
        'created_at': now.toIso8601String(),
      });
    }
  }

  static Map<String, Object?> _alarmToDbRow(
    Alarm alarm, {
    required bool includeId,
  }) {
    final row = <String, Object?>{
      'label': alarm.label,
      'hour': alarm.hour,
      'minute': alarm.minute,
      'days_of_week_json': jsonEncode(alarm.daysOfWeek),
      'repeat_enabled': alarm.repeatEnabled ? 1 : 0,
      'enabled': alarm.enabled ? 1 : 0,
      'sound_source': alarm.soundSource,
      'sound_uri': alarm.soundUri,
      'vibration_pattern': alarm.vibrationPattern,
      'gentle_wake_enabled': alarm.gentleWakeEnabled ? 1 : 0,
      'volume_start': alarm.volumeStart,
      'volume_max': alarm.volumeMax,
      'snooze_duration_min': alarm.snoozeDurationMin,
      'snooze_max': alarm.snoozeMax,
      'wakeup_check_delay_min': alarm.wakeupCheckDelayMin,
      'quick_alarm': alarm.quickAlarm ? 1 : 0,
      'created_at': alarm.createdAt.toIso8601String(),
      'updated_at': alarm.updatedAt.toIso8601String(),
    };
    if (includeId) {
      row['id'] = alarm.id;
    }
    return row;
  }

  static Alarm _alarmFromDbRow(
    Map<String, Object?> row,
    List<AlarmChallengeConfig> challenges,
  ) {
    List<int> days = const <int>[];
    final rawDays = row['days_of_week_json'] as String? ?? '[]';
    try {
      final decoded = jsonDecode(rawDays);
      if (decoded is List) {
        days = decoded.whereType<num>().map((e) => e.toInt()).toList();
      }
    } catch (_) {
      days = const <int>[];
    }

    return Alarm(
      id: row['id'] as int,
      label: row['label'] as String? ?? '',
      hour: row['hour'] as int,
      minute: row['minute'] as int,
      daysOfWeek: days,
      repeatEnabled: (row['repeat_enabled'] as int? ?? 0) == 1,
      enabled: (row['enabled'] as int? ?? 1) == 1,
      soundSource: row['sound_source'] as String? ?? 'BUNDLED',
      soundUri: row['sound_uri'] as String?,
      vibrationPattern: row['vibration_pattern'] as String? ?? 'STANDARD',
      gentleWakeEnabled: (row['gentle_wake_enabled'] as int? ?? 1) == 1,
      volumeStart: row['volume_start'] as int? ?? 20,
      volumeMax: row['volume_max'] as int? ?? 80,
      snoozeDurationMin: row['snooze_duration_min'] as int? ?? 5,
      snoozeMax: row['snooze_max'] as int? ?? 3,
      wakeupCheckDelayMin: row['wakeup_check_delay_min'] as int? ?? 0,
      quickAlarm: (row['quick_alarm'] as int? ?? 0) == 1,
      challenges: List<AlarmChallengeConfig>.unmodifiable(challenges),
      createdAt: DateTime.tryParse(row['created_at'] as String? ?? '') ??
          DateTime.now(),
      updatedAt: DateTime.tryParse(row['updated_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
