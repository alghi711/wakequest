/// Global WakeQuest app-level settings stored in SQLite `app_settings`.
class AppSettings {
  const AppSettings({
    this.id = 1,
    this.defaultSnoozeMinutes = 5,
    this.maxSnoozeCount = 3,
    this.gentleWakeEnabled = true,
    this.safeVolumeLimit = 80,
    this.themeMode = 'LIGHT',
    this.onboardingCompleted = false,
    this.permissionGuideCompleted = false,
    this.permissionGuideStep = 0,
    this.permissionGuideCompletedAt,
    this.lastPermissionAuditAt,
    this.cameraPermissionAcknowledged = false,
    this.audioStoragePermissionAcknowledged = false,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final int defaultSnoozeMinutes;
  final int maxSnoozeCount;
  final bool gentleWakeEnabled;
  final int safeVolumeLimit;
  final String themeMode;
  final bool onboardingCompleted;
  final bool permissionGuideCompleted;
  final int permissionGuideStep;
  final DateTime? permissionGuideCompletedAt;
  final DateTime? lastPermissionAuditAt;
  final bool cameraPermissionAcknowledged;
  final bool audioStoragePermissionAcknowledged;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory AppSettings.defaults([DateTime? now]) {
    final ts = now ?? DateTime.now();
    return AppSettings(
      createdAt: ts,
      updatedAt: ts,
    );
  }

  factory AppSettings.fromDbMap(Map<String, Object?> row) {
    return AppSettings(
      id: row['id'] as int? ?? 1,
      defaultSnoozeMinutes: row['default_snooze_minutes'] as int? ?? 5,
      maxSnoozeCount: row['max_snooze_count'] as int? ?? 3,
      gentleWakeEnabled: (row['gentle_wake_enabled'] as int? ?? 1) == 1,
      safeVolumeLimit: (row['safe_volume_limit'] as int? ?? 80).clamp(20, 100),
      themeMode: _normalizeThemeMode(row['theme_mode'] as String?),
      onboardingCompleted: (row['onboarding_completed'] as int? ?? 0) == 1,
      permissionGuideCompleted:
          (row['permission_guide_completed'] as int? ?? 0) == 1,
      permissionGuideStep: (row['permission_guide_step'] as int? ?? 0).clamp(0, 6),
      permissionGuideCompletedAt: _parseNullableDate(
        row['permission_guide_completed_at'] as String?,
      ),
      lastPermissionAuditAt: _parseNullableDate(
        row['last_permission_audit_at'] as String?,
      ),
      cameraPermissionAcknowledged:
          (row['camera_permission_acknowledged'] as int? ?? 0) == 1,
      audioStoragePermissionAcknowledged:
          (row['audio_storage_permission_acknowledged'] as int? ?? 0) == 1,
      createdAt: DateTime.tryParse(row['created_at'] as String? ?? '') ??
          DateTime.now(),
      updatedAt: DateTime.tryParse(row['updated_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, Object?> toDbMap() {
    return <String, Object?>{
      'default_snooze_minutes': defaultSnoozeMinutes.clamp(1, 60),
      'max_snooze_count': maxSnoozeCount.clamp(0, 10),
      'gentle_wake_enabled': gentleWakeEnabled ? 1 : 0,
      'safe_volume_limit': safeVolumeLimit.clamp(20, 100),
      'theme_mode': _normalizeThemeMode(themeMode),
      'onboarding_completed': onboardingCompleted ? 1 : 0,
      'permission_guide_completed': permissionGuideCompleted ? 1 : 0,
      'permission_guide_step': permissionGuideStep.clamp(0, 6),
      'permission_guide_completed_at':
          permissionGuideCompletedAt?.toIso8601String(),
      'last_permission_audit_at': lastPermissionAuditAt?.toIso8601String(),
      'camera_permission_acknowledged': cameraPermissionAcknowledged ? 1 : 0,
      'audio_storage_permission_acknowledged':
          audioStoragePermissionAcknowledged ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  AppSettings copyWith({
    int? id,
    int? defaultSnoozeMinutes,
    int? maxSnoozeCount,
    bool? gentleWakeEnabled,
    int? safeVolumeLimit,
    String? themeMode,
    bool? onboardingCompleted,
    bool? permissionGuideCompleted,
    int? permissionGuideStep,
    DateTime? permissionGuideCompletedAt,
    DateTime? lastPermissionAuditAt,
    bool? cameraPermissionAcknowledged,
    bool? audioStoragePermissionAcknowledged,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return AppSettings(
      id: id ?? this.id,
      defaultSnoozeMinutes: defaultSnoozeMinutes ?? this.defaultSnoozeMinutes,
      maxSnoozeCount: maxSnoozeCount ?? this.maxSnoozeCount,
      gentleWakeEnabled: gentleWakeEnabled ?? this.gentleWakeEnabled,
      safeVolumeLimit: safeVolumeLimit ?? this.safeVolumeLimit,
      themeMode: themeMode ?? this.themeMode,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      permissionGuideCompleted:
          permissionGuideCompleted ?? this.permissionGuideCompleted,
      permissionGuideStep: permissionGuideStep ?? this.permissionGuideStep,
      permissionGuideCompletedAt:
          permissionGuideCompletedAt ?? this.permissionGuideCompletedAt,
      lastPermissionAuditAt:
          lastPermissionAuditAt ?? this.lastPermissionAuditAt,
      cameraPermissionAcknowledged:
          cameraPermissionAcknowledged ?? this.cameraPermissionAcknowledged,
      audioStoragePermissionAcknowledged: audioStoragePermissionAcknowledged ??
          this.audioStoragePermissionAcknowledged,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static String _normalizeThemeMode(String? raw) {
    switch (raw?.toUpperCase()) {
      case 'DARK':
        return 'DARK';
      case 'SYSTEM':
        return 'SYSTEM';
      case 'LIGHT':
      default:
        return 'LIGHT';
    }
  }

  static DateTime? _parseNullableDate(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }
}
