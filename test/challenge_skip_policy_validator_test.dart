import 'package:flutter_test/flutter_test.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/services/challenges/challenge_skip_policy_validator.dart';
import 'package:wakequest/features/challenges/models/challenge_run_state.dart';

void main() {
  test('validates combination draft: rejects all-optional or >5 steps and normalizes cleanly',
      () {
    const allOptional = [
      AlarmChallengeConfig(
        id: 1,
        type: ChallengeType.math,
        sequenceOrder: 2,
        isRequired: false,
      ),
      AlarmChallengeConfig(
        id: 2,
        type: ChallengeType.typing,
        sequenceOrder: 2,
        isRequired: false,
      ),
    ];

    final report = ChallengeSkipPolicyValidator.validateCombination(allOptional);
    expect(report.isValid, isFalse);
    expect(report.errors.first, contains('Minimal 1 tantangan harus berstatus Wajib'));
    expect(report.warnings, isNotEmpty);

    final normalized = ChallengeSkipPolicyValidator.normalizeForSave(allOptional);
    expect(normalized[0].isRequired, isTrue);
    expect(normalized[0].sequenceOrder, 1);
    expect(normalized[1].isRequired, isFalse);
    expect(normalized[1].sequenceOrder, 2);

    final validReport =
        ChallengeSkipPolicyValidator.validateCombination(normalized);
    expect(validReport.isValid, isTrue);
    expect(validReport.requiredCount, 1);
    expect(validReport.optionalCount, 1);

    final tooMany = List<AlarmChallengeConfig>.generate(
      6,
      (i) => AlarmChallengeConfig(
        id: i + 1,
        type: ChallengeType.math,
        sequenceOrder: i + 1,
      ),
    );
    expect(
      ChallengeSkipPolicyValidator.validateCombination(tooMany).isValid,
      isFalse,
    );
  });

  test('enforces skip lock on required challenges and verifies chain completion gate',
      () {
    var session = const ChallengeRunSession(
      alarmLabel: 'Tes Skip',
      challenges: [
        AlarmChallengeConfig(
          id: 1,
          type: ChallengeType.math,
          sequenceOrder: 1,
          isRequired: true,
        ),
        AlarmChallengeConfig(
          id: 2,
          type: ChallengeType.memory,
          sequenceOrder: 2,
          isRequired: false,
        ),
      ],
    );

    final denyReq =
        ChallengeSkipPolicyValidator.evaluateSkipRequest(session, 0);
    expect(denyReq.allowed, isFalse);
    expect(denyReq.reasonCode, 'REQUIRED_STEP_LOCKED');

    final allowOpt =
        ChallengeSkipPolicyValidator.evaluateSkipRequest(session, 1);
    expect(allowOpt.allowed, isTrue);
    expect(allowOpt.reasonCode, 'OPTIONAL_SKIP_ALLOWED');

    // Before completing required step 0, cannot dismiss
    session = session.markStepSkipped(1);
    var eval = ChallengeSkipPolicyValidator.evaluateChainCompletion(session);
    expect(eval.canDismissAlarm, isFalse);
    expect(eval.pendingRequiredIndices, [0]);

    // After completing required step 0, chain completion passes
    session = session.markStepCompleted(0);
    eval = ChallengeSkipPolicyValidator.evaluateChainCompletion(session);
    expect(eval.canDismissAlarm, isTrue);
    expect(eval.completedRequiredCount, 1);
    expect(eval.skippedOptionalCount, 1);
  });
}
