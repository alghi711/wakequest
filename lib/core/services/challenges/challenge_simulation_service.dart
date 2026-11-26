import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/services/challenges/challenge_skip_policy_validator.dart';
import 'package:wakequest/core/services/challenges/math_challenge_engine.dart';
import 'package:wakequest/core/services/challenges/memory_challenge_engine.dart';
import 'package:wakequest/core/services/challenges/puzzle_challenge_engine.dart';
import 'package:wakequest/core/services/challenges/typing_challenge_engine.dart';
import 'package:wakequest/features/challenges/models/challenge_run_state.dart';

class SimulationStepPayload {
  const SimulationStepPayload({
    required this.config,
    this.mathQuestions,
    this.memoryPuzzle,
    this.typingPrompt,
    this.puzzleBoard,
  });

  final AlarmChallengeConfig config;
  final List<MathQuestion>? mathQuestions;
  final MemorySequencePuzzle? memoryPuzzle;
  final TypingPrompt? typingPrompt;
  final PuzzleBoardState? puzzleBoard;
}

class ChallengeSimulationSummary {
  const ChallengeSimulationSummary({
    required this.alarmLabel,
    required this.completedCount,
    required this.skippedCount,
    required this.totalCount,
    required this.totalAttempts,
    required this.elapsed,
    required this.cancelled,
    required this.allCompleted,
  });

  /// Hard guarantee: simulation summaries are never persisted to SQLite.
  bool get persistedToDatabase => false;

  final String alarmLabel;
  final int completedCount;
  final int skippedCount;
  final int totalCount;
  final int totalAttempts;
  final Duration elapsed;
  final bool cancelled;
  final bool allCompleted;
}

class ChallengeSimulationState {
  const ChallengeSimulationState({
    required this.session,
    required this.payloads,
    required this.startedAt,
    this.finishedAt,
    this.cancelled = false,
    this.lastSkipRejectedReason,
  });

  final ChallengeRunSession session;
  final List<SimulationStepPayload> payloads;
  final DateTime startedAt;
  final DateTime? finishedAt;
  final bool cancelled;
  final String? lastSkipRejectedReason;

  bool get isFinished => cancelled || session.allCompleted;
  bool get persistedToDatabase => false;

  SimulationStepPayload? get currentPayload {
    if (payloads.isEmpty) return null;
    return payloads[session.currentIndex.clamp(0, payloads.length - 1)];
  }
}

/// Pure in-memory challenge combination simulation engine ("Mode Uji Coba").
/// Uses the exact production challenge generators and skip policy rules while
/// guaranteeing ZERO writes to SQLite and ZERO native alarm scheduling.
class ChallengeSimulationService {
  ChallengeSimulationService({DateTime Function()? nowProvider})
      : _nowProvider = nowProvider ?? DateTime.now;

  final DateTime Function() _nowProvider;

  ChallengeSimulationState startSimulation({
    required String alarmLabel,
    required List<AlarmChallengeConfig> draftChallenges,
    int? seed,
  }) {
    final normalized =
        ChallengeSkipPolicyValidator.normalizeForSave(draftChallenges);
    final payloads = <SimulationStepPayload>[];
    for (var i = 0; i < normalized.length; i++) {
      final item = normalized[i];
      final stepSeed = seed != null ? seed + (i * 31) : null;
      payloads.add(_buildPayload(item, stepSeed));
    }

    final now = _nowProvider();
    return ChallengeSimulationState(
      session: ChallengeRunSession(
        alarmLabel: alarmLabel.trim().isEmpty ? 'Uji Coba Alarm' : alarmLabel,
        challenges: normalized,
      ),
      payloads: List<SimulationStepPayload>.unmodifiable(payloads),
      startedAt: now,
      finishedAt: normalized.isEmpty ? now : null,
    );
  }

  ChallengeSimulationState recordWrongAttempt(ChallengeSimulationState state) {
    if (state.isFinished || state.session.challenges.isEmpty) return state;
    final next = state.session.recordAttempt(state.session.currentIndex);
    return ChallengeSimulationState(
      session: next,
      payloads: state.payloads,
      startedAt: state.startedAt,
    );
  }

  ChallengeSimulationState completeCurrentStep(ChallengeSimulationState state) {
    if (state.isFinished || state.session.challenges.isEmpty) return state;
    final next = state.session.markStepCompleted(state.session.currentIndex);
    return ChallengeSimulationState(
      session: next,
      payloads: state.payloads,
      startedAt: state.startedAt,
      finishedAt: next.allCompleted ? _nowProvider() : null,
    );
  }

  ChallengeSimulationState skipCurrentOptionalStep(
    ChallengeSimulationState state,
  ) {
    if (state.isFinished || state.session.challenges.isEmpty) return state;
    final decision = ChallengeSkipPolicyValidator.evaluateSkipRequest(
      state.session,
      state.session.currentIndex,
    );
    if (!decision.allowed) {
      return ChallengeSimulationState(
        session: state.session,
        payloads: state.payloads,
        startedAt: state.startedAt,
        lastSkipRejectedReason: decision.reasonCode,
      );
    }

    final next = state.session.markStepSkipped(state.session.currentIndex);
    return ChallengeSimulationState(
      session: next,
      payloads: state.payloads,
      startedAt: state.startedAt,
      finishedAt: next.allCompleted ? _nowProvider() : null,
    );
  }

  ChallengeSimulationState cancelSimulation(ChallengeSimulationState state) {
    if (state.isFinished) return state;
    return ChallengeSimulationState(
      session: state.session,
      payloads: state.payloads,
      startedAt: state.startedAt,
      finishedAt: _nowProvider(),
      cancelled: true,
    );
  }

  ChallengeSimulationSummary buildSummary(ChallengeSimulationState state) {
    final end = state.finishedAt ?? _nowProvider();
    final elapsed = end.difference(state.startedAt);
    return ChallengeSimulationSummary(
      alarmLabel: state.session.alarmLabel,
      completedCount: state.session.completedCount,
      skippedCount: state.session.skippedCount,
      totalCount: state.session.totalCount,
      totalAttempts: state.session.totalAttempts,
      elapsed: elapsed.isNegative ? Duration.zero : elapsed,
      cancelled: state.cancelled,
      allCompleted: !state.cancelled && state.session.allCompleted,
    );
  }

  SimulationStepPayload _buildPayload(AlarmChallengeConfig config, int? seed) {
    return switch (config.type) {
      ChallengeType.math => SimulationStepPayload(
          config: config,
          mathQuestions: MathChallengeEngine.generateQuestions(
            config.difficulty,
            seed: seed,
          ),
        ),
      ChallengeType.memory => SimulationStepPayload(
          config: config,
          memoryPuzzle: MemoryChallengeEngine.generatePuzzle(
            config.difficulty,
            seed: seed,
          ),
        ),
      ChallengeType.typing => SimulationStepPayload(
          config: config,
          typingPrompt: TypingChallengeEngine.generatePrompt(
            config.difficulty,
            seed: seed,
          ),
        ),
      ChallengeType.puzzle => SimulationStepPayload(
          config: config,
          puzzleBoard: PuzzleChallengeEngine.generateBoard(
            config.difficulty,
            seed: seed,
          ),
        ),
      ChallengeType.qr || ChallengeType.photo => SimulationStepPayload(
          config: config,
        ),
    };
  }
}
