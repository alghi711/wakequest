import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/services/alarm_runtime_emergency_controller.dart';
import 'package:wakequest/core/services/challenges/sequential_challenge_executor.dart';
import 'package:wakequest/core/services/local_qr_scanner_service.dart';

class CameraChallengeSafetyPlan {
  const CameraChallengeSafetyPlan({
    required this.cameraReady,
    required this.shouldOfferFallbackChallenge,
    required this.recommendedFallbackType,
    required this.advisoryMessage,
  });

  /// Hard safety invariant: Emergency Stop can NEVER be disabled or hidden.
  bool get emergencyStopAlwaysAvailable => true;

  final bool cameraReady;
  final bool shouldOfferFallbackChallenge;
  final ChallengeType recommendedFallbackType;
  final String advisoryMessage;
}

/// Evaluates camera failure states (denied permission, missing hardware,
/// repeated scan/recognition failures) and guarantees that both a non-camera
/// fallback AND unconditional Emergency Stop remain immediately actionable.
class CameraChallengeSafetyGuard {
  const CameraChallengeSafetyGuard({
    this.scannerService,
    this.emergencyController,
  });

  static const int fallbackPromptFailureThreshold = 3;

  final LocalQrScannerService? scannerService;
  final AlarmRuntimeEmergencyController? emergencyController;

  Future<CameraChallengeSafetyPlan> evaluateRuntimeSafety({
    required int consecutiveFailures,
    ChallengeType preferredFallback = ChallengeType.math,
    CameraAvailabilityStatus? availabilityOverride,
  }) async {
    final availability = availabilityOverride ??
        (scannerService != null
            ? await scannerService!.checkCameraAvailability()
            : const CameraAvailabilityStatus(
                hasCameraHardware: true,
                cameraPermissionGranted: true,
                readyForLocalScan: true,
              ));

    final safeFallback = (preferredFallback == ChallengeType.qr ||
            preferredFallback == ChallengeType.photo)
        ? ChallengeType.math
        : preferredFallback;

    if (!availability.hasCameraHardware) {
      return CameraChallengeSafetyPlan(
        cameraReady: false,
        shouldOfferFallbackChallenge: true,
        recommendedFallbackType: safeFallback,
        advisoryMessage:
            'Kamera tidak tersedia pada perangkat ini. Gunakan ${safeFallback.title} atau Hentikan Darurat.',
      );
    }

    if (!availability.cameraPermissionGranted) {
      return CameraChallengeSafetyPlan(
        cameraReady: false,
        shouldOfferFallbackChallenge: true,
        recommendedFallbackType: safeFallback,
        advisoryMessage:
            'Izin kamera ditolak. Beralih ke ${safeFallback.title} atau tekan Hentikan Darurat kapan saja.',
      );
    }

    if (consecutiveFailures >= fallbackPromptFailureThreshold) {
      return CameraChallengeSafetyPlan(
        cameraReady: true,
        shouldOfferFallbackChallenge: true,
        recommendedFallbackType: safeFallback,
        advisoryMessage:
            'Sudah $consecutiveFailures× gagal memindai/mengenali objek. Kamu bisa beralih ke ${safeFallback.title} atau tekan Hentikan Darurat.',
      );
    }

    return CameraChallengeSafetyPlan(
      cameraReady: true,
      shouldOfferFallbackChallenge: false,
      recommendedFallbackType: safeFallback,
      advisoryMessage:
          'Kamera lokal aktif. Tombol Hentikan Darurat tetap selalu tersedia tanpa menyelesaikan tantangan.',
    );
  }

  /// Unconditionally stops the active alarm from any QR/Photo screen.
  Future<AlarmRuntimeEmergencyOutcome?> triggerEmergencyStopNow({
    required Alarm alarm,
    SequentialExecutionState? executionState,
    int snoozeCount = 0,
    int finalVolumePercent = 0,
  }) async {
    final controller = emergencyController;
    if (controller == null) return null;
    if (executionState != null) {
      controller.attachSession(alarm: alarm, executionState: executionState);
    } else if (controller.activeAlarm == null) {
      controller.attachSession(alarm: alarm);
    }
    return controller.invokeEmergencyStop(
      alarmOverride: alarm,
      snoozeCount: snoozeCount,
      finalVolumePercent: finalVolumePercent,
    );
  }
}
