import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/photo_target_service.dart';
import 'package:wakequest/core/services/qr_target_service.dart';

class AlarmTargetValidationIssue {
  const AlarmTargetValidationIssue({
    required this.challengeType,
    required this.code,
    required this.message,
  });

  final ChallengeType challengeType;
  final String code;
  final String message;
}

class AlarmTargetValidationResult {
  const AlarmTargetValidationResult({
    required this.isValid,
    required this.issues,
  });

  final bool isValid;
  final List<AlarmTargetValidationIssue> issues;

  bool get hasMissingQrTarget =>
      issues.any((i) => i.code == 'MISSING_QR_TARGET');

  bool get hasMissingPhotoTarget =>
      issues.any((i) => i.code == 'MISSING_PHOTO_TARGET');
}

class AlarmTargetValidationException implements Exception {
  const AlarmTargetValidationException(this.result);

  final AlarmTargetValidationResult result;

  @override
  String toString() =>
      'AlarmTargetValidationException: ${result.issues.map((i) => i.message).join(' | ')}';
}

/// Enforces that any alarm configured with a QR or Photo Challenge has a valid
/// target (either inline in config or persisted in SQLite `qr_targets` / `photo_targets`)
/// before saving to SQLite and scheduling with AlarmManager.
class AlarmChallengeTargetValidator {
  const AlarmChallengeTargetValidator({
    this.qrTargetService,
    this.photoTargetService,
  });

  final QrTargetService? qrTargetService;
  final PhotoTargetService? photoTargetService;

  Future<AlarmTargetValidationResult> validateAlarmBeforeSave(
    Alarm alarm,
  ) async {
    final issues = <AlarmTargetValidationIssue>[];

    for (final challenge in alarm.challenges) {
      if (challenge.type == ChallengeType.qr) {
        final inlineQr =
            (challenge.config['qrValue'] as String? ?? '').trim();
        var hasTarget = inlineQr.isNotEmpty;
        if (!hasTarget && alarm.id > 0 && qrTargetService != null) {
          final existing = await qrTargetService!.fetchTargetForAlarm(alarm.id);
          hasTarget = existing != null && existing.qrValue.trim().isNotEmpty;
        }
        if (!hasTarget) {
          issues.add(
            const AlarmTargetValidationIssue(
              challengeType: ChallengeType.qr,
              code: 'MISSING_QR_TARGET',
              message:
                  'Tantangan QR membutuhkan QR Code terdaftar sebelum alarm dapat disimpan.',
            ),
          );
        }
      } else if (challenge.type == ChallengeType.photo) {
        final inlineLabel =
            (challenge.config['targetLabel'] as String? ?? '').trim();
        var hasTarget = inlineLabel.isNotEmpty;
        if (!hasTarget && alarm.id > 0 && photoTargetService != null) {
          final existing =
              await photoTargetService!.fetchTargetForAlarm(alarm.id);
          hasTarget =
              existing != null && existing.targetLabel.trim().isNotEmpty;
        }
        if (!hasTarget) {
          issues.add(
            const AlarmTargetValidationIssue(
              challengeType: ChallengeType.photo,
              code: 'MISSING_PHOTO_TARGET',
              message:
                  'Tantangan Foto membutuhkan objek target sebelum alarm dapat disimpan.',
            ),
          );
        } else {
          final threshold =
              (challenge.config['confidenceThreshold'] as num?)?.toDouble();
          if (threshold != null && (threshold < 0.3 || threshold > 0.99)) {
            issues.add(
              const AlarmTargetValidationIssue(
                challengeType: ChallengeType.photo,
                code: 'INVALID_PHOTO_THRESHOLD',
                message: 'Ambang akurasi foto harus berada antara 30% dan 99%.',
              ),
            );
          }
        }
      }
    }

    return AlarmTargetValidationResult(
      isValid: issues.isEmpty,
      issues: List<AlarmTargetValidationIssue>.unmodifiable(issues),
    );
  }

  /// Validates [alarm], rejects with [AlarmTargetValidationException] if any QR
  /// or Photo challenge lacks a target, otherwise saves the alarm and syncs
  /// `qr_targets` / `photo_targets` tables in SQLite.
  Future<Alarm> validateAndSaveAlarm({
    required SqliteAlarmRepository alarmRepository,
    required Alarm alarm,
    bool isUpdate = false,
  }) async {
    final validation = await validateAlarmBeforeSave(alarm);
    if (!validation.isValid) {
      throw AlarmTargetValidationException(validation);
    }

    final saved = isUpdate
        ? await alarmRepository.updateAlarmAsync(alarm)
        : await alarmRepository.createAlarmAsync(alarm);

    // Sync inline QR & Photo target metadata into dedicated SQLite target tables
    for (final challenge in saved.challenges) {
      if (challenge.type == ChallengeType.qr && qrTargetService != null) {
        final val = (challenge.config['qrValue'] as String? ?? '').trim();
        if (val.isNotEmpty) {
          await qrTargetService!.assignQrToAlarm(
            alarmId: saved.id,
            label: (challenge.config['qrLabel'] as String? ?? 'QR Terdaftar'),
            qrValue: val,
            locationHint: (challenge.config['locationHint'] as String? ?? ''),
          );
        }
      } else if (challenge.type == ChallengeType.photo &&
          photoTargetService != null) {
        final label =
            (challenge.config['targetLabel'] as String? ?? '').trim();
        if (label.isNotEmpty) {
          await photoTargetService!.saveTargetForAlarm(
            alarmId: saved.id,
            targetLabel: label,
            displayName: (challenge.config['displayName'] as String? ?? label),
            confidenceThreshold:
                (challenge.config['confidenceThreshold'] as num?)?.toDouble() ??
                    0.65,
            fallbackChallengeType: ChallengeType.fromCode(
              challenge.config['fallbackType'] as String? ?? 'MATH',
            ),
          );
        }
      }
    }

    return saved;
  }
}
