import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/repositories/alarm_challenge_repository.dart';
import 'package:wakequest/core/services/qr_target_service.dart';

class CameraAvailabilityStatus {
  const CameraAvailabilityStatus({
    required this.hasCameraHardware,
    required this.cameraPermissionGranted,
    required this.readyForLocalScan,
  });

  final bool hasCameraHardware;
  final bool cameraPermissionGranted;
  final bool readyForLocalScan;
}

class QrMatchResult {
  const QrMatchResult({
    required this.matched,
    required this.scannedValue,
    required this.expectedValue,
    required this.feedbackMessage,
    this.errorType,
  });

  final bool matched;
  final String scannedValue;
  final String expectedValue;
  final String feedbackMessage;
  final String? errorType;
}

/// Local offline QR scanning and payload verification service.
/// Connects to Android's `com.wakequest.wakequest/camera_vision` MethodChannel
/// and validates scanned QR values against SQLite `qr_targets`.
class LocalQrScannerService {
  LocalQrScannerService({
    required this.qrTargetService,
    this.challengeRepository,
    MethodChannel? channel,
    DateTime Function()? nowProvider,
  })  : _channel = channel ?? defaultChannel,
        _nowProvider = nowProvider ?? DateTime.now;

  static const MethodChannel defaultChannel = MethodChannel(
    'com.wakequest.wakequest/camera_vision',
  );

  final QrTargetService qrTargetService;
  final SqliteAlarmChallengeRepository? challengeRepository;
  final MethodChannel _channel;
  final DateTime Function() _nowProvider;

  Future<CameraAvailabilityStatus> checkCameraAvailability() async {
    if (kIsWeb) {
      return const CameraAvailabilityStatus(
        hasCameraHardware: false,
        cameraPermissionGranted: false,
        readyForLocalScan: false,
      );
    }
    try {
      final raw = await _channel
          .invokeMapMethod<String, dynamic>('checkCameraAvailability');
      return CameraAvailabilityStatus(
        hasCameraHardware: raw?['hasCameraHardware'] as bool? ?? false,
        cameraPermissionGranted:
            raw?['cameraPermissionGranted'] as bool? ?? false,
        readyForLocalScan: raw?['readyForLocalScan'] as bool? ?? false,
      );
    } on MissingPluginException {
      return const CameraAvailabilityStatus(
        hasCameraHardware: false,
        cameraPermissionGranted: false,
        readyForLocalScan: false,
      );
    } on PlatformException {
      return const CameraAvailabilityStatus(
        hasCameraHardware: false,
        cameraPermissionGranted: false,
        readyForLocalScan: false,
      );
    }
  }

  Future<bool> requestCameraPermission() async {
    if (kIsWeb) return false;
    try {
      final granted =
          await _channel.invokeMethod<bool>('requestCameraPermission');
      return granted ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<String?> scanQrOnce({String? simulatedPayload}) async {
    if (kIsWeb) return simulatedPayload;
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'scanQrOnce',
        <String, Object?>{'simulatedPayload': simulatedPayload},
      );
      if (raw == null || raw['scanned'] != true) return null;
      final payload = (raw['payload'] as String? ?? '').trim();
      return payload.isEmpty ? null : payload;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Pure local exact QR matching with trimmed payload normalization.
  static QrMatchResult matchPayloads({
    required String scannedValue,
    required String expectedValue,
    String targetLabel = 'QR Target',
  }) {
    final cleanScanned = scannedValue.trim();
    final cleanExpected = expectedValue.trim();

    if (cleanExpected.isEmpty) {
      return QrMatchResult(
        matched: false,
        scannedValue: cleanScanned,
        expectedValue: cleanExpected,
        errorType: 'NO_TARGET_REGISTERED',
        feedbackMessage:
            'Belum ada target QR terdaftar untuk alarm ini. Gunakan tantangan pengganti.',
      );
    }

    if (cleanScanned.isEmpty) {
      return QrMatchResult(
        matched: false,
        scannedValue: cleanScanned,
        expectedValue: cleanExpected,
        errorType: 'EMPTY_SCAN',
        feedbackMessage: 'QR tidak terbaca. Dekatkan kamera dan pastikan cahaya cukup.',
      );
    }

    if (cleanScanned == cleanExpected) {
      return QrMatchResult(
        matched: true,
        scannedValue: cleanScanned,
        expectedValue: cleanExpected,
        feedbackMessage: 'QR "$targetLabel" cocok! Tantangan selesai.',
      );
    }

    return QrMatchResult(
      matched: false,
      scannedValue: cleanScanned,
      expectedValue: cleanExpected,
      errorType: 'QR_MISMATCH',
      feedbackMessage:
          'QR tidak cocok. Pastikan kamu memindai "$targetLabel" yang sudah didaftarkan.',
    );
  }

  /// Verifies [scannedValue] against the alarm's registered SQLite QR target
  /// and optionally records the attempt into `challenge_attempts`.
  Future<QrMatchResult> verifyForAlarm({
    required int alarmId,
    required String scannedValue,
    int? alarmLogId,
    DateTime? startedAt,
    int attemptNo = 1,
  }) async {
    final target = await qrTargetService.fetchTargetForAlarm(alarmId);
    final outcome = matchPayloads(
      scannedValue: scannedValue,
      expectedValue: target?.qrValue ?? '',
      targetLabel: target?.label ?? 'QR Target',
    );

    if (alarmLogId != null && challengeRepository != null) {
      final now = _nowProvider();
      final start = startedAt ?? now;
      await challengeRepository!.insertAttempt(
        ChallengeAttemptRecord(
          alarmLogId: alarmLogId,
          challengeType: ChallengeType.qr,
          difficulty: ChallengeDifficulty.medium,
          startedAt: start,
          completedAt: now,
          success: outcome.matched,
          attemptNo: attemptNo < 1 ? 1 : attemptNo,
          durationMs: now.difference(start).inMilliseconds.clamp(0, 3600000),
          errorType: outcome.errorType,
        ),
      );
    }

    return outcome;
  }
}
