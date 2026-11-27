import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/services/challenges/combination_alarm_stop_service.dart';
import 'package:wakequest/core/services/challenges/sequential_challenge_executor.dart';
import 'package:wakequest/core/services/local_photo_recognition_service.dart';
import 'package:wakequest/core/services/local_qr_scanner_service.dart';

class CameraChallengeStepOutcome {
  const CameraChallengeStepOutcome({
    required this.stepPassed,
    required this.alarmStopped,
    required this.executionState,
    required this.feedbackMessage,
    this.stopOutcome,
    this.errorType,
  });

  final bool stepPassed;
  final bool alarmStopped;
  final SequentialExecutionState executionState;
  final String feedbackMessage;
  final CombinationStopOutcome? stopOutcome;
  final String? errorType;
}

/// Connects local offline QR scan verification and local Photo recognition
/// directly to the sequential challenge runner and alarm dismissal pipeline.
class QrPhotoAlarmCompletionService {
  const QrPhotoAlarmCompletionService({
    required this.qrScannerService,
    required this.photoRecognitionService,
    required this.executor,
    required this.combinationStopService,
  });

  final LocalQrScannerService qrScannerService;
  final LocalPhotoRecognitionService photoRecognitionService;
  final SequentialChallengeExecutor executor;
  final CombinationAlarmStopService combinationStopService;

  Future<CameraChallengeStepOutcome> submitQrScanAndAdvance({
    required Alarm alarm,
    required SequentialExecutionState executionState,
    required String scannedValue,
    int snoozeCount = 0,
    int finalVolumePercent = 0,
  }) async {
    final attemptNo =
        executionState.session.attemptsForStep(executionState.session.currentIndex) + 1;
    final match = await qrScannerService.verifyForAlarm(
      alarmId: alarm.id,
      scannedValue: scannedValue,
      alarmLogId: executionState.alarmLogId,
      startedAt: executionState.stepStartedAt,
      attemptNo: attemptNo,
    );

    if (!match.matched) {
      final updated = await executor.recordWrongAttempt(
        executionState,
        errorType: match.errorType ?? 'QR_MISMATCH',
      );
      return CameraChallengeStepOutcome(
        stepPassed: false,
        alarmStopped: false,
        executionState: updated,
        feedbackMessage: match.feedbackMessage,
        errorType: match.errorType,
      );
    }

    final advanced = await executor.completeCurrentStep(executionState);
    final stopOutcome = await combinationStopService
        .tryStopAfterRequiredChallenges(
      alarm: alarm,
      executionState: advanced,
      snoozeCount: snoozeCount,
      finalVolumePercent: finalVolumePercent,
    );

    return CameraChallengeStepOutcome(
      stepPassed: true,
      alarmStopped: stopOutcome.alarmStopped,
      executionState: advanced,
      feedbackMessage: stopOutcome.alarmStopped
          ? 'QR cocok! Semua tantangan selesai dan alarm dimatikan.'
          : '${match.feedbackMessage} Lanjut ke tantangan berikutnya.',
      stopOutcome: stopOutcome,
    );
  }

  Future<CameraChallengeStepOutcome> submitPhotoCaptureAndAdvance({
    required Alarm alarm,
    required SequentialExecutionState executionState,
    List<DetectedLabelCandidate>? candidatesOverride,
    String? localImagePath,
    int snoozeCount = 0,
    int finalVolumePercent = 0,
  }) async {
    final attemptNo =
        executionState.session.attemptsForStep(executionState.session.currentIndex) + 1;
    final match = await photoRecognitionService.verifyPhotoForAlarm(
      alarmId: alarm.id,
      candidatesOverride: candidatesOverride,
      localImagePath: localImagePath,
      alarmLogId: executionState.alarmLogId,
      startedAt: executionState.stepStartedAt,
      attemptNo: attemptNo,
    );

    if (!match.matched) {
      final updated = await executor.recordWrongAttempt(
        executionState,
        errorType: match.errorType ?? 'OBJECT_MISMATCH',
      );
      return CameraChallengeStepOutcome(
        stepPassed: false,
        alarmStopped: false,
        executionState: updated,
        feedbackMessage: match.feedbackMessage,
        errorType: match.errorType,
      );
    }

    final advanced = await executor.completeCurrentStep(executionState);
    final stopOutcome = await combinationStopService
        .tryStopAfterRequiredChallenges(
      alarm: alarm,
      executionState: advanced,
      snoozeCount: snoozeCount,
      finalVolumePercent: finalVolumePercent,
    );

    return CameraChallengeStepOutcome(
      stepPassed: true,
      alarmStopped: stopOutcome.alarmStopped,
      executionState: advanced,
      feedbackMessage: stopOutcome.alarmStopped
          ? 'Foto objek cocok! Semua tantangan selesai dan alarm dimatikan.'
          : '${match.feedbackMessage} Lanjut ke tantangan berikutnya.',
      stopOutcome: stopOutcome,
    );
  }
}
