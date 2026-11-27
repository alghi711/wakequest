import 'package:wakequest/core/models/alarm_challenge.dart';

class RegisteredQrEntry {
  const RegisteredQrEntry({
    this.id = 0,
    required this.label,
    required this.qrValue,
    this.locationHint = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final String label;
  final String qrValue;
  final String locationHint;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toDbMap({bool includeId = false}) {
    final map = <String, Object?>{
      'label': label.trim(),
      'qr_value': qrValue.trim(),
      'location_hint': locationHint.trim(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
    if (includeId && id > 0) map['id'] = id;
    return map;
  }

  factory RegisteredQrEntry.fromDbMap(Map<String, Object?> row) {
    final created = DateTime.tryParse(row['created_at'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0);
    return RegisteredQrEntry(
      id: row['id'] as int? ?? 0,
      label: row['label'] as String? ?? '',
      qrValue: row['qr_value'] as String? ?? '',
      locationHint: row['location_hint'] as String? ?? '',
      createdAt: created,
      updatedAt:
          DateTime.tryParse(row['updated_at'] as String? ?? '') ?? created,
    );
  }
}

class QrTargetRecord {
  const QrTargetRecord({
    this.id = 0,
    required this.alarmId,
    required this.qrValue,
    required this.label,
    this.locationHint = '',
    this.isActive = true,
    required this.createdAt,
    this.updatedAt,
  });

  final int id;
  final int alarmId;
  final String qrValue;
  final String label;
  final String locationHint;
  final bool isActive;
  final DateTime createdAt;
  final DateTime? updatedAt;

  Map<String, Object?> toDbMap({bool includeId = false}) {
    final map = <String, Object?>{
      'alarm_id': alarmId,
      'qr_value': qrValue.trim(),
      'label': label.trim(),
      'location_hint': locationHint.trim(),
      'is_active': isActive ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
      'updated_at': (updatedAt ?? createdAt).toIso8601String(),
    };
    if (includeId && id > 0) map['id'] = id;
    return map;
  }

  factory QrTargetRecord.fromDbMap(Map<String, Object?> row) {
    final created = DateTime.tryParse(row['created_at'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0);
    return QrTargetRecord(
      id: row['id'] as int? ?? 0,
      alarmId: row['alarm_id'] as int,
      qrValue: row['qr_value'] as String? ?? '',
      label: row['label'] as String? ?? '',
      locationHint: row['location_hint'] as String? ?? '',
      isActive: (row['is_active'] as int? ?? 1) == 1,
      createdAt: created,
      updatedAt: DateTime.tryParse(row['updated_at'] as String? ?? ''),
    );
  }
}

class PhotoTargetRecord {
  const PhotoTargetRecord({
    this.id = 0,
    required this.alarmId,
    required this.targetLabel,
    this.displayName = '',
    this.confidenceThreshold = 0.65,
    this.modelKey = 'mlkit_default',
    this.fallbackChallengeType = ChallengeType.math,
    this.isActive = true,
    required this.createdAt,
    this.updatedAt,
  });

  final int id;
  final int alarmId;
  final String targetLabel;
  final String displayName;
  final double confidenceThreshold;
  final String modelKey;
  final ChallengeType fallbackChallengeType;
  final bool isActive;
  final DateTime createdAt;
  final DateTime? updatedAt;

  Map<String, Object?> toDbMap({bool includeId = false}) {
    final map = <String, Object?>{
      'alarm_id': alarmId,
      'target_label': targetLabel.trim().toLowerCase(),
      'display_name': displayName.trim().isEmpty
          ? targetLabel.trim()
          : displayName.trim(),
      'confidence_threshold': confidenceThreshold.clamp(0.3, 0.99),
      'model_key': modelKey.trim().isEmpty ? 'mlkit_default' : modelKey.trim(),
      'fallback_challenge_code': fallbackChallengeType.code,
      'is_active': isActive ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
      'updated_at': (updatedAt ?? createdAt).toIso8601String(),
    };
    if (includeId && id > 0) map['id'] = id;
    return map;
  }

  factory PhotoTargetRecord.fromDbMap(Map<String, Object?> row) {
    final created = DateTime.tryParse(row['created_at'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0);
    return PhotoTargetRecord(
      id: row['id'] as int? ?? 0,
      alarmId: row['alarm_id'] as int,
      targetLabel: row['target_label'] as String? ?? '',
      displayName: row['display_name'] as String? ?? '',
      confidenceThreshold:
          (row['confidence_threshold'] as num?)?.toDouble() ?? 0.65,
      modelKey: row['model_key'] as String? ?? 'mlkit_default',
      fallbackChallengeType: ChallengeType.fromCode(
        row['fallback_challenge_code'] as String? ?? 'MATH',
      ),
      isActive: (row['is_active'] as int? ?? 1) == 1,
      createdAt: created,
      updatedAt: DateTime.tryParse(row['updated_at'] as String? ?? ''),
    );
  }
}
