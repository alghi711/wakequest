/// Persistent record stored in SQLite `permission_guide_states`.
class PermissionGuideStateRecord {
  const PermissionGuideStateRecord({
    required this.permissionKey,
    required this.isGranted,
    required this.isCritical,
    this.promptCount = 0,
    required this.lastCheckedAt,
    this.lastGrantedAt,
    this.lastDeniedAt,
    this.userDismissed = false,
    required this.updatedAt,
  });

  static const String notifications = 'NOTIFICATIONS';
  static const String exactAlarm = 'EXACT_ALARM';
  static const String fullScreenIntent = 'FULL_SCREEN_INTENT';
  static const String batteryOptimization = 'BATTERY_OPTIMIZATION';
  static const String camera = 'CAMERA';
  static const String audioStorage = 'AUDIO_STORAGE';

  static const List<String> allKeys = <String>[
    notifications,
    exactAlarm,
    fullScreenIntent,
    batteryOptimization,
    camera,
    audioStorage,
  ];

  final String permissionKey;
  final bool isGranted;
  final bool isCritical;
  final int promptCount;
  final DateTime lastCheckedAt;
  final DateTime? lastGrantedAt;
  final DateTime? lastDeniedAt;
  final bool userDismissed;
  final DateTime updatedAt;

  factory PermissionGuideStateRecord.fromDbMap(Map<String, Object?> row) {
    return PermissionGuideStateRecord(
      permissionKey: row['permission_key'] as String? ?? '',
      isGranted: (row['is_granted'] as int? ?? 0) == 1,
      isCritical: (row['is_critical'] as int? ?? 0) == 1,
      promptCount: row['prompt_count'] as int? ?? 0,
      lastCheckedAt: DateTime.tryParse(row['last_checked_at'] as String? ?? '') ??
          DateTime.now(),
      lastGrantedAt: _parseNullable(row['last_granted_at'] as String?),
      lastDeniedAt: _parseNullable(row['last_denied_at'] as String?),
      userDismissed: (row['user_dismissed'] as int? ?? 0) == 1,
      updatedAt: DateTime.tryParse(row['updated_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, Object?> toDbMap() {
    return <String, Object?>{
      'permission_key': permissionKey,
      'is_granted': isGranted ? 1 : 0,
      'is_critical': isCritical ? 1 : 0,
      'prompt_count': promptCount < 0 ? 0 : promptCount,
      'last_checked_at': lastCheckedAt.toIso8601String(),
      'last_granted_at': lastGrantedAt?.toIso8601String(),
      'last_denied_at': lastDeniedAt?.toIso8601String(),
      'user_dismissed': userDismissed ? 1 : 0,
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  PermissionGuideStateRecord copyWith({
    String? permissionKey,
    bool? isGranted,
    bool? isCritical,
    int? promptCount,
    DateTime? lastCheckedAt,
    DateTime? lastGrantedAt,
    DateTime? lastDeniedAt,
    bool? userDismissed,
    DateTime? updatedAt,
  }) {
    return PermissionGuideStateRecord(
      permissionKey: permissionKey ?? this.permissionKey,
      isGranted: isGranted ?? this.isGranted,
      isCritical: isCritical ?? this.isCritical,
      promptCount: promptCount ?? this.promptCount,
      lastCheckedAt: lastCheckedAt ?? this.lastCheckedAt,
      lastGrantedAt: lastGrantedAt ?? this.lastGrantedAt,
      lastDeniedAt: lastDeniedAt ?? this.lastDeniedAt,
      userDismissed: userDismissed ?? this.userDismissed,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static DateTime? _parseNullable(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }
}
