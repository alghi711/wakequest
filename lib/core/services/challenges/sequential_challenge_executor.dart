import 'dart:convert';

import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/repositories/alarm_challenge_repository.dart';
import 'package:wakequest/features/challenges/models/challenge_run_state.dart';

enum CombinationRunStatus {
  inProgress('IN_PROGRESS'),
  completed('COMPLETED'),
  emergencyStopped('EMERGENCY_STOPPED'),
  abandoned('ABANDONED');

  const CombinationRunStatus(this.code);
  final String code;

  static CombinationRunStatus fromCode(String? raw) {
    final norm = (raw ?? '').trim().toUpperCase();
    for (final v in CombinationRunStatus.values) {
      if (v.code == norm) return v;
    }
    return CombinationRunStatus.inProgress;
  }
}

class SequentialExecutionState {
  const SequentialExecutionState({
    required this.runId,
    required this.alarmId,
    required this.alarmLogId,
    required this.session,
    required this.status,
    required this.startedAt,
    required this.stepStartedAt,
    this.completedAt,
    this.lastActionRejectedReason,
  });

  final int runId;
  final int alarmId;
  final int alarmLogId;
  final ChallengeRunSession session;
  final CombinationRunStatus status;
  final DateTime startedAt;
  final DateTime stepStartedAt;
  final DateTime? completedAt;
  final String? lastActionRejectedReason;

  bool get isFinished =>
      status == CombinationRunStatus.completed ||
      status == CombinationRunStatus.emergencyStopped;

  ChallengeRunResult buildResult(DateTime finishedAt) {
    final steps = <ChallengeStepResult>[];
    for (var i = 0; i < session.challenges.length; i++) {
      steps.add(
        ChallengeStepResult(
          challenge: session.challenges[i],
          completed: session.completedSteps.contains(i),
          skipped: session.skippedSteps.contains(i),
          attempts: session.attemptsForStep(i),
        ),
      );
    }
    return ChallengeRunResult(
      allCompleted: session.allCompleted,
      emergencyStopped: status == CombinationRunStatus.emergencyStopped,
      totalAttempts: session.totalAttempts,
      completedCount: session.completedCount,
      skippedCount: session.skippedCount,
      totalCount: session.totalCount,
      steps: List<ChallengeStepResult>.unmodifiable(steps),
      completedAt: finishedAt,
    );
  }
}

/// Executes an alarm's multi-challenge combination strictly in sequential order,
/// persisting every step transition to SQLite `challenge_combination_runs` and
/// `challenge_attempts` so progress survives backgrounding or process restarts.
class SequentialChallengeExecutor {
  SequentialChallengeExecutor({
    required this.database,
    SqliteAlarmChallengeRepository? challengeRepository,
    DateTime Function()? nowProvider,
  })  : _challengeRepository = challengeRepository ??
            SqliteAlarmChallengeRepository(database: database),
        _nowProvider = nowProvider ?? DateTime.now;

  final WakeQuestDatabase database;
  final SqliteAlarmChallengeRepository _challengeRepository;
  final DateTime Function() _nowProvider;

  Future<SequentialExecutionState> startRun({
    required Alarm alarm,
    required int alarmLogId,
  }) async {
    final now = _nowProvider();
    final session = ChallengeRunSession.fromAlarm(alarm);
    final status = session.challenges.isEmpty
        ? CombinationRunStatus.completed
        : CombinationRunStatus.inProgress;

    final db = await database.open();
    final alarmExists = (await db.query(
      DbTables.alarms,
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [alarm.id],
      limit: 1,
    ))
        .isNotEmpty;

    final runId = await db.insert(DbTables.challengeCombinationRuns, {
      'alarm_id': alarmExists ? alarm.id : null,
      'alarm_log_id': alarmLogId,
      'total_steps': session.challenges.length,
      'current_step_index': 0,
      'completed_steps_json': '[]',
      'skipped_steps_json': '[]',
      'attempts_by_step_json': '{}',
      'status': status.code,
      'started_at': now.toIso8601String(),
      'updated_at': now.toIso8601String(),
      'completed_at':
          status == CombinationRunStatus.completed ? now.toIso8601String() : null,
    });

    return SequentialExecutionState(
      runId: runId,
      alarmId: alarm.id,
      alarmLogId: alarmLogId,
      session: session,
      status: status,
      startedAt: now,
      stepStartedAt: now,
      completedAt: status == CombinationRunStatus.completed ? now : null,
    );
  }

  /// Restores an in-progress run from SQLite (for example after Activity recreation).
  Future<SequentialExecutionState?> resumeRun({
    required Alarm alarm,
    required int alarmLogId,
  }) async {
    final db = await database.open();
    final rows = await db.query(
      DbTables.challengeCombinationRuns,
      where: 'alarm_log_id = ?',
      whereArgs: [alarmLogId],
      orderBy: 'id DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;

    final row = rows.first;
    final baseSession = ChallengeRunSession.fromAlarm(alarm);
    final completed = _decodeIntSet(row['completed_steps_json'] as String?);
    final skipped = _decodeIntSet(row['skipped_steps_json'] as String?);
    final attempts = _decodeAttemptsMap(row['attempts_by_step_json'] as String?);
    final maxIdx = baseSession.challenges.isEmpty
        ? 0
        : baseSession.challenges.length - 1;
    final currentIdx = (row['current_step_index'] as int? ?? 0).clamp(0, maxIdx);
    final startedAt = DateTime.tryParse(row['started_at'] as String? ?? '') ??
        _nowProvider();
    final completedRaw = row['completed_at'] as String?;

    return SequentialExecutionState(
      runId: row['id'] as int,
      alarmId: alarm.id,
      alarmLogId: alarmLogId,
      session: ChallengeRunSession(
        alarmLabel: baseSession.alarmLabel,
        challenges: baseSession.challenges,
        currentIndex: currentIdx,
        attemptsByStep: attempts,
        completedSteps: completed,
        skippedSteps: skipped,
      ),
      status: CombinationRunStatus.fromCode(row['status'] as String?),
      startedAt: startedAt,
      stepStartedAt: _nowProvider(),
      completedAt: completedRaw != null ? DateTime.tryParse(completedRaw) : null,
    );
  }

  Future<SequentialExecutionState> recordWrongAttempt(
    SequentialExecutionState state, {
    String errorType = 'WRONG_ANSWER',
  }) async {
    if (state.isFinished || state.session.challenges.isEmpty) return state;

    final now = _nowProvider();
    final idx = state.session.currentIndex;
    final current = state.session.currentChallenge;
    final nextSession = state.session.recordAttempt(idx);

    await _challengeRepository.insertAttempt(
      ChallengeAttemptRecord(
        alarmLogId: state.alarmLogId,
        challengeType: current.type,
        alarmChallengeId: current.id > 0 ? current.id : null,
        difficulty: current.difficulty,
        startedAt: state.stepStartedAt,
        completedAt: now,
        success: false,
        attemptNo: nextSession.attemptsForStep(idx),
        durationMs: now.difference(state.stepStartedAt).inMilliseconds,
        errorType: errorType,
      ),
    );

    await _persistRun(
      runId: state.runId,
      session: nextSession,
      status: state.status,
      now: now,
      completedAt: null,
    );

    return SequentialExecutionState(
      runId: state.runId,
      alarmId: state.alarmId,
      alarmLogId: state.alarmLogId,
      session: nextSession,
      status: state.status,
      startedAt: state.startedAt,
      stepStartedAt: state.stepStartedAt,
    );
  }

  Future<SequentialExecutionState> completeCurrentStep(
    SequentialExecutionState state,
  ) async {
    if (state.isFinished || state.session.challenges.isEmpty) return state;

    final now = _nowProvider();
    final idx = state.session.currentIndex;
    final current = state.session.currentChallenge;
    final nextSession = state.session.markStepCompleted(idx);
    final finished = nextSession.allCompleted;
    final nextStatus = finished
        ? CombinationRunStatus.completed
        : CombinationRunStatus.inProgress;

    await _challengeRepository.insertAttempt(
      ChallengeAttemptRecord(
        alarmLogId: state.alarmLogId,
        challengeType: current.type,
        alarmChallengeId: current.id > 0 ? current.id : null,
        difficulty: current.difficulty,
        startedAt: state.stepStartedAt,
        completedAt: now,
        success: true,
        attemptNo: nextSession.attemptsForStep(idx),
        durationMs: now.difference(state.stepStartedAt).inMilliseconds,
      ),
    );

    await _persistRun(
      runId: state.runId,
      session: nextSession,
      status: nextStatus,
      now: now,
      completedAt: finished ? now : null,
    );

    return SequentialExecutionState(
      runId: state.runId,
      alarmId: state.alarmId,
      alarmLogId: state.alarmLogId,
      session: nextSession,
      status: nextStatus,
      startedAt: state.startedAt,
      stepStartedAt: now,
      completedAt: finished ? now : null,
    );
  }

  Future<SequentialExecutionState> skipCurrentOptionalStep(
    SequentialExecutionState state,
  ) async {
    if (state.isFinished || state.session.challenges.isEmpty) return state;

    final idx = state.session.currentIndex;
    final current = state.session.currentChallenge;
    if (current.isRequired) {
      return SequentialExecutionState(
        runId: state.runId,
        alarmId: state.alarmId,
        alarmLogId: state.alarmLogId,
        session: state.session,
        status: state.status,
        startedAt: state.startedAt,
        stepStartedAt: state.stepStartedAt,
        lastActionRejectedReason: 'REQUIRED_STEP_CANNOT_SKIP',
      );
    }

    final now = _nowProvider();
    final nextSession = state.session.markStepSkipped(idx);
    final finished = nextSession.allCompleted;
    final nextStatus = finished
        ? CombinationRunStatus.completed
        : CombinationRunStatus.inProgress;

    await _persistRun(
      runId: state.runId,
      session: nextSession,
      status: nextStatus,
      now: now,
      completedAt: finished ? now : null,
    );

    return SequentialExecutionState(
      runId: state.runId,
      alarmId: state.alarmId,
      alarmLogId: state.alarmLogId,
      session: nextSession,
      status: nextStatus,
      startedAt: state.startedAt,
      stepStartedAt: now,
      completedAt: finished ? now : null,
    );
  }

  Future<SequentialExecutionState> abortWithEmergencyStop(
    SequentialExecutionState state,
  ) async {
    final now = _nowProvider();
    await _persistRun(
      runId: state.runId,
      session: state.session,
      status: CombinationRunStatus.emergencyStopped,
      now: now,
      completedAt: now,
    );
    return SequentialExecutionState(
      runId: state.runId,
      alarmId: state.alarmId,
      alarmLogId: state.alarmLogId,
      session: state.session,
      status: CombinationRunStatus.emergencyStopped,
      startedAt: state.startedAt,
      stepStartedAt: state.stepStartedAt,
      completedAt: now,
    );
  }

  Future<void> _persistRun({
    required int runId,
    required ChallengeRunSession session,
    required CombinationRunStatus status,
    required DateTime now,
    required DateTime? completedAt,
  }) async {
    final db = await database.open();
    final attemptsEncoded = <String, int>{
      for (final entry in session.attemptsByStep.entries)
        entry.key.toString(): entry.value,
    };
    await db.update(
      DbTables.challengeCombinationRuns,
      {
        'current_step_index': session.currentIndex,
        'completed_steps_json': jsonEncode(session.completedSteps.toList()..sort()),
        'skipped_steps_json': jsonEncode(session.skippedSteps.toList()..sort()),
        'attempts_by_step_json': jsonEncode(attemptsEncoded),
        'status': status.code,
        'updated_at': now.toIso8601String(),
        'completed_at': completedAt?.toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [runId],
    );
  }

  Set<int> _decodeIntSet(String? raw) {
    if (raw == null || raw.isEmpty) return const <int>{};
    try {
      final list = jsonDecode(raw);
      if (list is List) {
        return Set<int>.unmodifiable(list.whereType<num>().map((e) => e.toInt()));
      }
    } catch (_) {}
    return const <int>{};
  }

  Map<int, int> _decodeAttemptsMap(String? raw) {
    if (raw == null || raw.isEmpty) return const <int, int>{};
    try {
      final map = jsonDecode(raw);
      if (map is Map) {
        final out = <int, int>{};
        map.forEach((k, v) {
          final key = int.tryParse(k.toString());
          if (key != null && v is num) {
            out[key] = v.toInt();
          }
        });
        return Map<int, int>.unmodifiable(out);
      }
    } catch (_) {}
    return const <int, int>{};
  }
}
