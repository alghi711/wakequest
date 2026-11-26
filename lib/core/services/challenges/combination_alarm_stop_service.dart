import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/services/challenges/alarm_dismissal_coordinator.dart';
import 'package:wakequest/core/services/challenges/challenge_skip_policy_validator.dart';
import 'package:wakequest/core/services/challenges/sequential_challenge_executor.dart';

class CombinationStopOutcome {
  const CombinationStopOutcome({
    required this.alarmStopped,
    required this.emergencyStopped,
    required this.completedRequiredCount,
    required this.totalRequiredCount,
    required this.skippedOptionalCount,
    this.dismissalResult,
    this.reason,
  });

  final bool alarmStopped;
  final bool emergencyStopped;
  final int completedRequiredCount;
  final int totalRequiredCount;
  final int skippedOptionalCount;
  final AlarmDismissalResult? dismissalResult;
  final String? reason;
}

/// Evaluates a multi-challenge [SequentialExecutionState] and stops the ringing
/// alarm strictly once every required challenge has been completed (allowing
/// optional challenges to be skipped), while keeping Emergency Stop instant.
class CombinationAlarmStopService {
  CombinationAlarmStopService({
    required this.executor,
    required this.dismissalCoordinator,
    DateTime Function()? nowProvider,
  }) : _nowProvider = nowProvider ?? DateTime.now;

  final SequentialChallengeExecutor executor;
  final AlarmDismissalCoordinator dismissalCoordinator;
  final DateTime Function() _nowProvider;

  /// Checks whether all required challenges in [executionState] are satisfied
  /// and, if so, stops the active alarm, records SQLite logs, and schedules
  /// Wake-up Check / next recurrence.
  Future<CombinationStopOutcome> tryStopAfterRequiredChallenges({
    required Alarm alarm,
    required SequentialExecutionState executionState,
    int snoozeCount = 0,
    int finalVolumePercent = 0,
  }) async {
    final eval = ChallengeSkipPolicyValidator.evaluateChainCompletion(
      executionState.session,
    );

    if (eval.pendingRequiredIndices.isNotEmpty) {
      return CombinationStopOutcome(
        alarmStopped: false,
        emergencyStopped: false,
        completedRequiredCount: eval.completedRequiredCount,
        totalRequiredCount: eval.totalRequiredCount,
        skippedOptionalCount: eval.skippedOptionalCount,
        reason: 'REQUIRED_CHALLENGES_PENDING',
      );
    }

    // If any trailing optional steps remain untouched, fast-forward skip them
    // cleanly once all required steps are done so the chain completes cleanly.
    var finalState = executionState;
    while (!finalState.isFinished &&
        finalState.session.challenges.isNotEmpty &&
        !finalState.session.currentChallenge.isRequired) {
      final next = await executor.skipCurrentOptionalStep(finalState);
      if (next.lastActionRejectedReason != null) break;
      finalState = next;
    }

    final postEval = ChallengeSkipPolicyValidator.evaluateChainCompletion(
      finalState.session,
    );
    if (!postEval.canDismissAlarm) {
      return CombinationStopOutcome(
        alarmStopped: false,
        emergencyStopped: false,
        completedRequiredCount: postEval.completedRequiredCount,
        totalRequiredCount: postEval.totalRequiredCount,
        skippedOptionalCount: postEval.skippedOptionalCount,
        reason: 'CHAIN_NOT_FULLY_RESOLVED',
      );
    }

    final runResult = finalState.buildResult(_nowProvider());
    final dismissal = await dismissalCoordinator.dismissAlarm(
      alarm: alarm,
      alarmLogId: finalState.alarmLogId,
      challengeResult: runResult,
      snoozeCount: snoozeCount,
      finalVolumePercent: finalVolumePercent,
    );

    return CombinationStopOutcome(
      alarmStopped: dismissal.dismissed,
      emergencyStopped: dismissal.emergencyStopped,
      completedRequiredCount: postEval.completedRequiredCount,
      totalRequiredCount: postEval.totalRequiredCount,
      skippedOptionalCount: postEval.skippedOptionalCount,
      dismissalResult: dismissal,
      reason: dismissal.reason,
    );
  }

  /// Unconditionally aborts the chain and stops the alarm via Emergency Stop.
  Future<CombinationStopOutcome> stopWithEmergency({
    required Alarm alarm,
    required SequentialExecutionState executionState,
    int snoozeCount = 0,
    int finalVolumePercent = 0,
  }) async {
    final aborted = await executor.abortWithEmergencyStop(executionState);
    final eval = ChallengeSkipPolicyValidator.evaluateChainCompletion(
      aborted.session,
    );
    final runResult = aborted.buildResult(_nowProvider());
    final dismissal = await dismissalCoordinator.dismissAlarm(
      alarm: alarm,
      alarmLogId: aborted.alarmLogId,
      challengeResult: runResult,
      snoozeCount: snoozeCount,
      finalVolumePercent: finalVolumePercent,
    );

    return CombinationStopOutcome(
      alarmStopped: dismissal.dismissed,
      emergencyStopped: true,
      completedRequiredCount: eval.completedRequiredCount,
      totalRequiredCount: eval.totalRequiredCount,
      skippedOptionalCount: eval.skippedOptionalCount,
      dismissalResult: dismissal,
    );
  }
}
