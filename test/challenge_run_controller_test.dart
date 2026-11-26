import 'package:flutter_test/flutter_test.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/features/challenges/presentation/widgets/challenge_feedback_bar.dart';
import 'package:wakequest/features/challenges/state/challenge_run_controller.dart';

void main() {
  group('ChallengeRunController mock state manager', () {
    test('tracks attempts, retry epochs, log history, and completion', () {
      final controller = ChallengeRunController();
      var notifications = 0;
      controller.addListener(() => notifications++);

      expect(controller.session.totalCount, 3);
      expect(controller.session.currentIndex, 0);
      expect(controller.isFinished, isFalse);

      // Record wrong attempt on step 0
      controller.recordWrongAttempt('Salah hitung');
      expect(controller.currentStepAttempts, 1);
      expect(controller.feedbackKind, ChallengeFeedbackKind.error);
      expect(controller.attemptLog.length, 1);
      expect(controller.attemptLog.first.isSuccess, isFalse);

      // Retry step increments retry epoch
      controller.retryCurrentStep();
      expect(controller.stepRetryEpoch, 1);
      expect(controller.feedbackKind, ChallengeFeedbackKind.info);

      // Complete step 0 -> advances to step 1 and resets retryEpoch
      expect(controller.completeCurrentStep(), isNull);
      expect(controller.session.currentIndex, 1);
      expect(controller.stepRetryEpoch, 0);
      expect(controller.attemptLog.length, 2);
      expect(controller.attemptLog.last.isSuccess, isTrue);

      // Complete step 1 & step 2 -> finishes session
      expect(controller.completeCurrentStep(), isNull);
      final finalRes = controller.completeCurrentStep();
      expect(finalRes, isNotNull);
      expect(finalRes!.allCompleted, isTrue);
      expect(finalRes.emergencyStopped, isFalse);
      expect(finalRes.totalAttempts, 4);
      expect(controller.attemptLog.length, 4);
      expect(notifications, greaterThanOrEqualTo(5));

      // Reset restores pristine state
      controller.resetSession();
      expect(controller.isFinished, isFalse);
      expect(controller.session.currentIndex, 0);
      expect(controller.attemptLog, isEmpty);

      controller.dispose();
    });

    test('supports emergency stop mid-session without completing challenges',
        () {
      final controller = ChallengeRunController();
      controller.recordWrongAttempt('Belum tepat');
      final res = controller.triggerEmergencyStop();

      expect(res.emergencyStopped, isTrue);
      expect(res.allCompleted, isFalse);
      expect(res.completedCount, 0);
      expect(res.steps.first.challenge.type, ChallengeType.math);
      expect(controller.isFinished, isTrue);

      controller.dispose();
    });
  });
}
