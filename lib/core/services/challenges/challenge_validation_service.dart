import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/models/alarm_log.dart';
import 'package:wakequest/core/repositories/alarm_challenge_repository.dart';
import 'package:wakequest/core/repositories/alarm_log_repository.dart';
import 'package:wakequest/core/services/challenges/math_challenge_engine.dart';
import 'package:wakequest/core/services/challenges/memory_challenge_engine.dart';
import 'package:wakequest/core/services/challenges/puzzle_challenge_engine.dart';
import 'package:wakequest/core/services/challenges/typing_challenge_engine.dart';

class ChallengeValidationOutcome {
  const ChallengeValidationOutcome({
    required this.passed,
    required this.attemptRecord,
    required this.feedbackMessage,
    this.errorType,
  });

  final bool passed;
  final ChallengeAttemptRecord attemptRecord;
  final String feedbackMessage;
  final String? errorType;
}

class ChallengeAttemptSummary {
  const ChallengeAttemptSummary({
    required this.alarmLogId,
    required this.totalAttempts,
    required this.successfulAttempts,
    required this.failedAttempts,
    required this.totalDurationMs,
  });

  final int alarmLogId;
  final int totalAttempts;
  final int successfulAttempts;
  final int failedAttempts;
  final int totalDurationMs;
}

/// Validates user submissions across Math, Memory, Typing, and Puzzle challenges
/// and persists every attempt & final completion outcome into SQLite.
class ChallengeValidationService {
  ChallengeValidationService({
    required this.challengeRepository,
    required this.logRepository,
    DateTime Function()? nowProvider,
  }) : _nowProvider = nowProvider ?? DateTime.now;

  final SqliteAlarmChallengeRepository challengeRepository;
  final SqliteAlarmLogRepository logRepository;
  final DateTime Function() _nowProvider;

  Future<ChallengeValidationOutcome> validateAndRecordMath({
    required int alarmLogId,
    required MathQuestion question,
    required String userInput,
    required DateTime startedAt,
    required int attemptNo,
    int? alarmChallengeId,
  }) async {
    final result = MathChallengeEngine.validateAnswer(question, userInput);
    final feedback = result.isCorrect
        ? 'Jawaban matematika benar!'
        : switch (result.errorType) {
            'EMPTY_INPUT' => 'Masukkan jawaban angka terlebih dahulu.',
            'INVALID_NUMBER' => 'Jawaban harus berupa angka yang valid.',
            _ => 'Jawaban belum tepat, coba hitung lagi.',
          };

    return _recordAttempt(
      alarmLogId: alarmLogId,
      challengeType: ChallengeType.math,
      alarmChallengeId: alarmChallengeId,
      difficulty: question.difficulty,
      startedAt: startedAt,
      attemptNo: attemptNo,
      passed: result.isCorrect,
      errorType: result.errorType,
      feedbackMessage: feedback,
    );
  }

  Future<ChallengeValidationOutcome> validateAndRecordMemory({
    required int alarmLogId,
    required List<int> expectedSequence,
    required List<int> enteredSequence,
    required ChallengeDifficulty difficulty,
    required DateTime startedAt,
    required int attemptNo,
    int? alarmChallengeId,
  }) async {
    final result = MemoryChallengeEngine.validateProgress(
      expectedSequence,
      enteredSequence,
    );
    final passed = result.status == MemoryCheckStatus.completed;
    final errorType = passed
        ? null
        : (result.status == MemoryCheckStatus.mismatch
            ? 'SEQUENCE_MISMATCH'
            : 'SEQUENCE_INCOMPLETE');
    final feedback = passed
        ? 'Urutan memori tepat!'
        : result.status == MemoryCheckStatus.mismatch
            ? 'Urutan salah pada langkah ke-${(result.mismatchIndex ?? 0) + 1}.'
            : 'Urutan belum lengkap.';

    return _recordAttempt(
      alarmLogId: alarmLogId,
      challengeType: ChallengeType.memory,
      alarmChallengeId: alarmChallengeId,
      difficulty: difficulty,
      startedAt: startedAt,
      attemptNo: attemptNo,
      passed: passed,
      errorType: errorType,
      feedbackMessage: feedback,
    );
  }

  Future<ChallengeValidationOutcome> validateAndRecordTyping({
    required int alarmLogId,
    required String targetSentence,
    required String typedText,
    required ChallengeDifficulty difficulty,
    required DateTime startedAt,
    required int attemptNo,
    int? alarmChallengeId,
  }) async {
    final evaluation = TypingChallengeEngine.evaluate(
      typed: typedText,
      target: targetSentence,
      difficulty: difficulty,
    );
    final feedback = evaluation.isExactMatch
        ? 'Kalimat sesuai 100%!'
        : switch (evaluation.errorType) {
            'EMPTY_INPUT' => 'Ketik kalimat yang ditampilkan.',
            'CASE_MISMATCH' =>
              'Perhatikan huruf besar/kecil pada tingkat Sulit.',
            'INCOMPLETE_TEXT' => 'Kalimat belum selesai diketik.',
            _ => 'Masih ada karakter yang belum cocok.',
          };

    return _recordAttempt(
      alarmLogId: alarmLogId,
      challengeType: ChallengeType.typing,
      alarmChallengeId: alarmChallengeId,
      difficulty: difficulty,
      startedAt: startedAt,
      attemptNo: attemptNo,
      passed: evaluation.isExactMatch,
      errorType: evaluation.errorType,
      feedbackMessage: feedback,
    );
  }

  Future<ChallengeValidationOutcome> validateAndRecordPuzzle({
    required int alarmLogId,
    required List<int> currentBoard,
    required ChallengeDifficulty difficulty,
    required DateTime startedAt,
    required int attemptNo,
    int? alarmChallengeId,
  }) async {
    final solved = PuzzleChallengeEngine.isSolved(currentBoard);
    return _recordAttempt(
      alarmLogId: alarmLogId,
      challengeType: ChallengeType.puzzle,
      alarmChallengeId: alarmChallengeId,
      difficulty: difficulty,
      startedAt: startedAt,
      attemptNo: attemptNo,
      passed: solved,
      errorType: solved ? null : 'BOARD_NOT_SOLVED',
      feedbackMessage:
          solved ? 'Puzzle berhasil disusun!' : 'Susunan puzzle belum selesai.',
    );
  }

  /// Marks the parent `alarm_logs` record as dismissed after all required
  /// challenges succeed.
  Future<AlarmLog?> markAllChallengesCompleted({
    required int alarmLogId,
    int? finalVolumePercent,
  }) async {
    final existing = await logRepository.fetchById(alarmLogId);
    if (existing == null) return null;
    final now = _nowProvider();
    final attempts = await challengeRepository.fetchAttemptsByLogId(alarmLogId);
    return logRepository.updateLog(
      existing.copyWith(
        dismissedAt: now,
        challengeCompleted: true,
        challengeAttempts: attempts.length > existing.challengeAttempts
            ? attempts.length
            : existing.challengeAttempts,
        finalVolumePercent: finalVolumePercent ?? existing.finalVolumePercent,
        finalStatus: AlarmLogStatus.dismissed,
      ),
    );
  }

  Future<ChallengeAttemptSummary> summarizeAttempts(int alarmLogId) async {
    final attempts = await challengeRepository.fetchAttemptsByLogId(alarmLogId);
    var ok = 0;
    var fail = 0;
    var durationMs = 0;
    for (final a in attempts) {
      if (a.success) {
        ok++;
      } else {
        fail++;
      }
      durationMs += a.durationMs;
    }
    return ChallengeAttemptSummary(
      alarmLogId: alarmLogId,
      totalAttempts: attempts.length,
      successfulAttempts: ok,
      failedAttempts: fail,
      totalDurationMs: durationMs,
    );
  }

  Future<ChallengeValidationOutcome> _recordAttempt({
    required int alarmLogId,
    required ChallengeType challengeType,
    required int? alarmChallengeId,
    required ChallengeDifficulty difficulty,
    required DateTime startedAt,
    required int attemptNo,
    required bool passed,
    required String? errorType,
    required String feedbackMessage,
  }) async {
    final now = _nowProvider();
    final durationMs = now.difference(startedAt).inMilliseconds;
    final saved = await challengeRepository.insertAttempt(
      ChallengeAttemptRecord(
        alarmLogId: alarmLogId,
        challengeType: challengeType,
        alarmChallengeId: alarmChallengeId,
        difficulty: difficulty,
        startedAt: startedAt,
        completedAt: now,
        success: passed,
        attemptNo: attemptNo < 1 ? 1 : attemptNo,
        durationMs: durationMs < 0 ? 0 : durationMs,
        errorType: errorType,
      ),
    );

    final log = await logRepository.fetchById(alarmLogId);
    if (log != null) {
      await logRepository.updateLog(
        log.copyWith(challengeAttempts: log.challengeAttempts + 1),
      );
    }

    return ChallengeValidationOutcome(
      passed: passed,
      attemptRecord: saved,
      feedbackMessage: feedbackMessage,
      errorType: errorType,
    );
  }
}
