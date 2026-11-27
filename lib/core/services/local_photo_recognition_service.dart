import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/models/qr_photo_targets.dart';
import 'package:wakequest/core/repositories/alarm_challenge_repository.dart';
import 'package:wakequest/core/services/local_qr_scanner_service.dart';
import 'package:wakequest/core/services/photo_target_service.dart';

class DetectedLabelCandidate {
  const DetectedLabelCandidate({
    required this.label,
    required this.confidence,
  });

  final String label;
  final double confidence;

  int get confidencePercent => (confidence * 100).round().clamp(0, 100);
}

class PhotoValidationOutcome {
  const PhotoValidationOutcome({
    required this.matched,
    required this.targetLabel,
    required this.targetDisplayName,
    required this.requiredThreshold,
    required this.feedbackMessage,
    this.bestCandidate,
    this.topCandidates = const <DetectedLabelCandidate>[],
    this.errorType,
  });

  /// Hard offline invariant: image classification never leaves the device.
  bool get processedOfflineOnly => true;

  final bool matched;
  final String targetLabel;
  final String targetDisplayName;
  final double requiredThreshold;
  final String feedbackMessage;
  final DetectedLabelCandidate? bestCandidate;
  final List<DetectedLabelCandidate> topCandidates;
  final String? errorType;
}

/// 100% offline local Photo Challenge validation service backed by on-device
/// ML Kit / TFLite label candidates and SQLite `photo_targets`.
class LocalPhotoRecognitionService {
  LocalPhotoRecognitionService({
    required this.photoTargetService,
    this.challengeRepository,
    MethodChannel? channel,
    DateTime Function()? nowProvider,
  })  : _channel = channel ?? LocalQrScannerService.defaultChannel,
        _nowProvider = nowProvider ?? DateTime.now;

  final PhotoTargetService photoTargetService;
  final SqliteAlarmChallengeRepository? challengeRepository;
  final MethodChannel _channel;
  final DateTime Function() _nowProvider;

  /// Pure local evaluation matching detected ML labels (including offline synonyms)
  /// against [target]'s required confidence threshold.
  static PhotoValidationOutcome evaluateCandidates({
    required PhotoTargetRecord target,
    required List<DetectedLabelCandidate> candidates,
  }) {
    final sorted = List<DetectedLabelCandidate>.from(candidates)
      ..sort((a, b) => b.confidence.compareTo(a.confidence));

    final displayName = target.displayName.trim().isEmpty
        ? target.targetLabel
        : target.displayName.trim();
    final thresholdPct = (target.confidenceThreshold * 100).round();

    if (sorted.isEmpty) {
      return PhotoValidationOutcome(
        matched: false,
        targetLabel: target.targetLabel,
        targetDisplayName: displayName,
        requiredThreshold: target.confidenceThreshold,
        errorType: 'NO_OBJECT_DETECTED',
        feedbackMessage:
            'Belum ada objek yang dikenali. Nyalakan lampu dan arahkan kamera ke $displayName.',
      );
    }

    final synonyms = PhotoTargetService.synonymsFor(target.targetLabel);
    DetectedLabelCandidate? bestMatchingLabel;
    for (final c in sorted) {
      final norm = c.label.trim().toLowerCase();
      if (synonyms.contains(norm) || norm == target.targetLabel.toLowerCase()) {
        bestMatchingLabel = c;
        break;
      }
    }

    if (bestMatchingLabel != null &&
        bestMatchingLabel.confidence >= target.confidenceThreshold) {
      return PhotoValidationOutcome(
        matched: true,
        targetLabel: target.targetLabel,
        targetDisplayName: displayName,
        requiredThreshold: target.confidenceThreshold,
        bestCandidate: bestMatchingLabel,
        topCandidates: List<DetectedLabelCandidate>.unmodifiable(sorted.take(5)),
        feedbackMessage:
            'Cocok! $displayName dikenali ${bestMatchingLabel.confidencePercent}% secara offline.',
      );
    }

    if (bestMatchingLabel != null) {
      return PhotoValidationOutcome(
        matched: false,
        targetLabel: target.targetLabel,
        targetDisplayName: displayName,
        requiredThreshold: target.confidenceThreshold,
        bestCandidate: bestMatchingLabel,
        topCandidates: List<DetectedLabelCandidate>.unmodifiable(sorted.take(5)),
        errorType: 'LOW_CONFIDENCE',
        feedbackMessage:
            '$displayName terdeteksi ${bestMatchingLabel.confidencePercent}%, butuh minimal $thresholdPct%. Dekatkan kamera atau tambah cahaya.',
      );
    }

    final top = sorted.first;
    return PhotoValidationOutcome(
      matched: false,
      targetLabel: target.targetLabel,
      targetDisplayName: displayName,
      requiredThreshold: target.confidenceThreshold,
      bestCandidate: top,
      topCandidates: List<DetectedLabelCandidate>.unmodifiable(sorted.take(5)),
      errorType: 'OBJECT_MISMATCH',
      feedbackMessage:
          'Objek terdeteksi "${top.label}" (${top.confidencePercent}%), bukan $displayName. Coba foto objek yang sesuai.',
    );
  }

  /// Invokes Android's local on-device classifier for [localImagePath].
  Future<List<DetectedLabelCandidate>> classifyLocalImage(
    String localImagePath, {
    String modelKey = 'mlkit_default',
  }) async {
    if (kIsWeb || localImagePath.trim().isEmpty) {
      return const <DetectedLabelCandidate>[];
    }
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'classifyLocalImage',
        <String, Object?>{
          'imagePath': localImagePath,
          'modelKey': modelKey,
        },
      );
      final list = raw?['candidates'];
      if (list is! List) return const <DetectedLabelCandidate>[];
      final out = <DetectedLabelCandidate>[];
      for (final item in list) {
        if (item is Map) {
          final label = (item['label'] as String? ?? '').trim();
          final conf = (item['confidence'] as num?)?.toDouble() ?? 0.0;
          if (label.isNotEmpty) {
            out.add(DetectedLabelCandidate(label: label, confidence: conf));
          }
        }
      }
      return List<DetectedLabelCandidate>.unmodifiable(out);
    } on MissingPluginException {
      return const <DetectedLabelCandidate>[];
    } on PlatformException {
      return const <DetectedLabelCandidate>[];
    }
  }

  /// Verifies a captured local photo against [alarmId]'s configured SQLite
  /// `photo_targets` row and optionally logs the attempt in `challenge_attempts`.
  Future<PhotoValidationOutcome> verifyPhotoForAlarm({
    required int alarmId,
    List<DetectedLabelCandidate>? candidatesOverride,
    String? localImagePath,
    int? alarmLogId,
    DateTime? startedAt,
    int attemptNo = 1,
  }) async {
    final target = await photoTargetService.fetchTargetForAlarm(alarmId);
    if (target == null) {
      return const PhotoValidationOutcome(
        matched: false,
        targetLabel: '',
        targetDisplayName: 'Objek Foto',
        requiredThreshold: 0.65,
        errorType: 'NO_TARGET_REGISTERED',
        feedbackMessage:
            'Target objek foto belum diatur untuk alarm ini. Gunakan tantangan pengganti.',
      );
    }

    final candidates = candidatesOverride ??
        await classifyLocalImage(
          localImagePath ?? '',
          modelKey: target.modelKey,
        );
    final outcome = evaluateCandidates(target: target, candidates: candidates);

    if (alarmLogId != null && challengeRepository != null) {
      final now = _nowProvider();
      final start = startedAt ?? now;
      await challengeRepository!.insertAttempt(
        ChallengeAttemptRecord(
          alarmLogId: alarmLogId,
          challengeType: ChallengeType.photo,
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
