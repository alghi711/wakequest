class QrTargetConfig {
  const QrTargetConfig({
    this.id = 0,
    required this.alarmId,
    required this.qrValue,
    this.label = '',
    required this.createdAt,
  });

  final int id;
  final int alarmId;
  final String qrValue;
  final String label;
  final DateTime createdAt;

  Map<String, Object?> toDbMap({bool includeId = false}) {
    final map = <String, Object?>{
      'alarm_id': alarmId,
      'qr_value': qrValue,
      'label': label,
      'created_at': createdAt.toIso8601String(),
    };
    if (includeId && id > 0) {
      map['id'] = id;
    }
    return map;
  }

  static QrTargetConfig fromDbMap(Map<String, Object?> map) {
    return QrTargetConfig(
      id: map['id'] as int? ?? 0,
      alarmId: map['alarm_id'] as int,
      qrValue: map['qr_value'] as String,
      label: map['label'] as String? ?? '',
      createdAt: DateTime.tryParse(map['created_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

class PhotoTargetConfig {
  const PhotoTargetConfig({
    this.id = 0,
    required this.alarmId,
    required this.targetLabel,
    this.confidenceThreshold = 0.65,
    this.modelKey = 'mlkit_default',
    required this.createdAt,
  });

  final int id;
  final int alarmId;
  final String targetLabel;
  final double confidenceThreshold;
  final String modelKey;
  final DateTime createdAt;

  Map<String, Object?> toDbMap({bool includeId = false}) {
    final map = <String, Object?>{
      'alarm_id': alarmId,
      'target_label': targetLabel,
      'confidence_threshold': confidenceThreshold,
      'model_key': modelKey,
      'created_at': createdAt.toIso8601String(),
    };
    if (includeId && id > 0) {
      map['id'] = id;
    }
    return map;
  }

  static PhotoTargetConfig fromDbMap(Map<String, Object?> map) {
    return PhotoTargetConfig(
      id: map['id'] as int? ?? 0,
      alarmId: map['alarm_id'] as int,
      targetLabel: map['target_label'] as String,
      confidenceThreshold:
          (map['confidence_threshold'] as num?)?.toDouble() ?? 0.65,
      modelKey: map['model_key'] as String? ?? 'mlkit_default',
      createdAt: DateTime.tryParse(map['created_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
