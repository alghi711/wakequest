import 'package:flutter/foundation.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/features/challenges/models/challenge_run_state.dart';
import 'package:wakequest/features/challenges/presentation/widgets/challenge_feedback_bar.dart';

class ChallengeAttemptRecord {
  const ChallengeAttemptRecord({
    required this.stepIndex,
    required this.challengeType,
    required this.difficulty,
    required this.attemptNumber,
    required this.isSuccess,
    required this.timestamp,
    this.feedback,
  });

  final int stepIndex;
  final ChallengeType challengeType;
  final ChallengeDifficulty difficulty;
  final int attemptNumber;
  final bool isSuccess;
  final DateTime timestamp;
  final String? feedback;
}

/// Reactive state controller for running a WakeQuest multi-challenge session
/// with in-memory mock attempt logs (ready to bind to SQLite in backend phase).
class ChallengeRunController extends ChangeNotifier {
  ChallengeRunController({
    ChallengeRunSession? initialSession,
    DateTime? startedAt,
  })  : _initialSession = initialSession ?? ChallengeRunSession.mockSample(),
        _session = initialSession ?? ChallengeRunSession.mockSample(),
        startedAt = startedAt ?? DateTime.now();

  final ChallengeRunSession _initialSession;
  final DateTime startedAt;
  final List<ChallengeAttemptRecord> _attemptLog = <ChallengeAttemptRecord>[];

  ChallengeRunSession _session;
  String? _statusMessage;
  ChallengeFeedbackKind _feedbackKind = ChallengeFeedbackKind.info;
  int _stepRetryEpoch = 0;
  ChallengeRunResult? _finalResult;

  ChallengeRunSession get session => _session;
  String? get statusMessage => _statusMessage;
  ChallengeFeedbackKind get feedbackKind => _feedbackKind;
  int get stepRetryEpoch => _stepRetryEpoch;
  ChallengeRunResult? get finalResult => _finalResult;
  bool get isFinished => _finalResult != null;

  List<ChallengeAttemptRecord> get attemptLog =>
      List<ChallengeAttemptRecord>.unmodifiable(_attemptLog);

  int get currentStepAttempts =>
      _session.attemptsForStep(_session.currentIndex);

  ChallengeRunResult? completeCurrentStep({DateTime? now}) {
    if (_finalResult != null) return _finalResult;

    final finishedIndex = _session.currentIndex;
    final active = _session.currentChallenge;
    final wasLast = _session.isLastStep;
    final updated = _session.markStepCompleted(finishedIndex);

    _attemptLog.add(
      ChallengeAttemptRecord(
        stepIndex: finishedIndex,
        challengeType: active.type,
        difficulty: active.difficulty,
        attemptNumber: updated.attemptsForStep(finishedIndex),
        isSuccess: true,
        timestamp: now ?? DateTime.now(),
      ),
    );

    _session = updated;
    _stepRetryEpoch = 0;
    _feedbackKind = ChallengeFeedbackKind.success;
    _statusMessage = wasLast
        ? 'Semua tantangan selesai! Alarm berhasil dimatikan.'
        : 'Tantangan ${finishedIndex + 1} selesai! Lanjut ke tantangan berikutnya.';

    if (updated.allCompleted) {
      _finalResult = updated.toResult(
        emergencyStopped: false,
        completedAt: now,
      );
    }

    notifyListeners();
    return _finalResult;
  }

  void recordWrongAttempt(String feedback, {DateTime? now}) {
    if (_finalResult != null) return;

    final idx = _session.currentIndex;
    final active = _session.currentChallenge;
    _session = _session.recordAttempt(idx);
    _feedbackKind = ChallengeFeedbackKind.error;
    _statusMessage = feedback;

    _attemptLog.add(
      ChallengeAttemptRecord(
        stepIndex: idx,
        challengeType: active.type,
        difficulty: active.difficulty,
        attemptNumber: _session.attemptsForStep(idx),
        isSuccess: false,
        timestamp: now ?? DateTime.now(),
        feedback: feedback,
      ),
    );
    notifyListeners();
  }

  void retryCurrentStep() {
    if (_finalResult != null) return;
    _stepRetryEpoch++;
    _feedbackKind = ChallengeFeedbackKind.info;
    _statusMessage =
        'Tahap ${_session.currentIndex + 1} diulang — silakan coba lagi dengan segar!';
    notifyListeners();
  }

  ChallengeRunResult? skipCurrentOptionalStep({DateTime? now}) {
    if (_finalResult != null) return _finalResult;
    final idx = _session.currentIndex;
    final active = _session.currentChallenge;
    if (active.isRequired) return null;

    final wasLast = _session.isLastStep;
    final updated = _session.markStepSkipped(idx);
    _session = updated;
    _stepRetryEpoch = 0;
    _feedbackKind = ChallengeFeedbackKind.info;
    _statusMessage = wasLast
        ? 'Tahap opsional dilewati. Rangkaian selesai!'
        : 'Tahap ${idx + 1} (opsional) dilewati. Lanjut ke tahap berikutnya.';

    if (updated.allCompleted) {
      _finalResult = updated.toResult(
        emergencyStopped: false,
        completedAt: now,
      );
    }

    notifyListeners();
    return _finalResult;
  }

  ChallengeRunResult triggerEmergencyStop({DateTime? now}) {
    _finalResult = _session.toResult(
      emergencyStopped: true,
      completedAt: now,
    );
    notifyListeners();
    return _finalResult!;
  }

  void resetSession() {
    _session = _initialSession;
    _attemptLog.clear();
    _statusMessage = null;
    _feedbackKind = ChallengeFeedbackKind.info;
    _stepRetryEpoch = 0;
    _finalResult = null;
    notifyListeners();
  }
}
