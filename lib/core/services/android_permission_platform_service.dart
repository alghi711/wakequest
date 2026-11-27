import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:wakequest/core/models/permission_guide_state.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';

/// Complete snapshot of Android runtime & special permissions queried over the
/// Kotlin MethodChannel `com.wakequest.wakequest/permissions`.
class AndroidPermissionStatusSnapshot {
  const AndroidPermissionStatusSnapshot({
    required this.notifications,
    required this.exactAlarm,
    required this.fullScreenIntent,
    required this.batteryOptimization,
    required this.camera,
    required this.audioStorage,
    this.sdkInt = 34,
    this.manufacturer = 'unknown',
    this.brand = 'unknown',
    this.isPowerSaveMode = false,
  });

  final bool notifications;
  final bool exactAlarm;
  final bool fullScreenIntent;
  final bool batteryOptimization;
  final bool camera;
  final bool audioStorage;
  final int sdkInt;
  final String manufacturer;
  final String brand;
  final bool isPowerSaveMode;

  bool get allCriticalAlarmGranted =>
      notifications && exactAlarm && fullScreenIntent;

  bool get allAlarmGranted => allCriticalAlarmGranted && batteryOptimization;

  int get grantedAlarmCount => <bool>[
        notifications,
        exactAlarm,
        fullScreenIntent,
        batteryOptimization,
      ].where((v) => v).length;

  List<AppPermissionType> get missingAlarmPermissions => <AppPermissionType>[
        if (!exactAlarm) AppPermissionType.exactAlarm,
        if (!notifications) AppPermissionType.notifications,
        if (!fullScreenIntent) AppPermissionType.fullScreenIntent,
        if (!batteryOptimization) AppPermissionType.batteryOptimization,
      ];

  /// Converts this live native status snapshot into SQLite-storable
  /// [PermissionGuideStateRecord] rows for auditing and UI sync.
  List<PermissionGuideStateRecord> toStateRecords(DateTime checkedAt) {
    return <PermissionGuideStateRecord>[
      PermissionGuideStateRecord(
        permissionKey: PermissionGuideStateRecord.notifications,
        isGranted: notifications,
        isCritical: true,
        lastCheckedAt: checkedAt,
        lastGrantedAt: notifications ? checkedAt : null,
        lastDeniedAt: notifications ? null : checkedAt,
        updatedAt: checkedAt,
      ),
      PermissionGuideStateRecord(
        permissionKey: PermissionGuideStateRecord.exactAlarm,
        isGranted: exactAlarm,
        isCritical: true,
        lastCheckedAt: checkedAt,
        lastGrantedAt: exactAlarm ? checkedAt : null,
        lastDeniedAt: exactAlarm ? null : checkedAt,
        updatedAt: checkedAt,
      ),
      PermissionGuideStateRecord(
        permissionKey: PermissionGuideStateRecord.fullScreenIntent,
        isGranted: fullScreenIntent,
        isCritical: true,
        lastCheckedAt: checkedAt,
        lastGrantedAt: fullScreenIntent ? checkedAt : null,
        lastDeniedAt: fullScreenIntent ? null : checkedAt,
        updatedAt: checkedAt,
      ),
      PermissionGuideStateRecord(
        permissionKey: PermissionGuideStateRecord.batteryOptimization,
        isGranted: batteryOptimization,
        isCritical: false,
        lastCheckedAt: checkedAt,
        lastGrantedAt: batteryOptimization ? checkedAt : null,
        lastDeniedAt: batteryOptimization ? null : checkedAt,
        updatedAt: checkedAt,
      ),
      PermissionGuideStateRecord(
        permissionKey: PermissionGuideStateRecord.camera,
        isGranted: camera,
        isCritical: false,
        lastCheckedAt: checkedAt,
        lastGrantedAt: camera ? checkedAt : null,
        lastDeniedAt: camera ? null : checkedAt,
        updatedAt: checkedAt,
      ),
      PermissionGuideStateRecord(
        permissionKey: PermissionGuideStateRecord.audioStorage,
        isGranted: audioStorage,
        isCritical: false,
        lastCheckedAt: checkedAt,
        lastGrantedAt: audioStorage ? checkedAt : null,
        lastDeniedAt: audioStorage ? null : checkedAt,
        updatedAt: checkedAt,
      ),
    ];
  }
}

/// Platform-channel client wrapping Kotlin `PermissionChecker` & `MainActivity`
/// for all 6 WakeQuest permissions (Notifications, Exact Alarm, Full-Screen
/// Intent, Battery Optimization, Camera, and Audio Storage).
class AndroidPermissionPlatformService {
  const AndroidPermissionPlatformService({MethodChannel? channel})
      : _channel = channel ?? defaultChannel;

  static const MethodChannel defaultChannel = MethodChannel(
    'com.wakequest.wakequest/permissions',
  );

  final MethodChannel _channel;

  Future<AndroidPermissionStatusSnapshot> checkDetailedPermissions() async {
    if (kIsWeb) {
      return const AndroidPermissionStatusSnapshot(
        notifications: true,
        exactAlarm: false,
        fullScreenIntent: false,
        batteryOptimization: false,
        camera: true,
        audioStorage: false,
        sdkInt: 0,
        manufacturer: 'web',
        brand: 'web',
      );
    }

    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'checkDetailedPermissions',
      );
      if (raw != null) {
        return AndroidPermissionStatusSnapshot(
          notifications: raw['notifications'] as bool? ?? false,
          exactAlarm: raw['exactAlarm'] as bool? ?? false,
          fullScreenIntent: raw['fullScreenIntent'] as bool? ?? false,
          batteryOptimization: raw['batteryOptimization'] as bool? ?? false,
          camera: raw['camera'] as bool? ?? false,
          audioStorage: raw['audioStorage'] as bool? ?? false,
          sdkInt: (raw['sdkInt'] as num?)?.toInt() ?? 34,
          manufacturer: raw['manufacturer'] as String? ?? 'unknown',
          brand: raw['brand'] as String? ?? 'unknown',
          isPowerSaveMode: raw['isPowerSaveMode'] as bool? ?? false,
        );
      }
    } on MissingPluginException {
      return _fallbackBasicCheck();
    } on PlatformException {
      return _fallbackBasicCheck();
    }

    return _fallbackBasicCheck();
  }

  Future<AndroidPermissionStatusSnapshot> _fallbackBasicCheck() async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'checkPermissions',
      );
      return AndroidPermissionStatusSnapshot(
        notifications: raw?['notifications'] as bool? ?? false,
        exactAlarm: raw?['exactAlarm'] as bool? ?? false,
        fullScreenIntent: raw?['fullScreenIntent'] as bool? ?? false,
        batteryOptimization: raw?['batteryOptimization'] as bool? ?? false,
        camera: raw?['camera'] as bool? ?? false,
        audioStorage: raw?['audioStorage'] as bool? ?? false,
      );
    } on MissingPluginException {
      return const AndroidPermissionStatusSnapshot(
        notifications: false,
        exactAlarm: false,
        fullScreenIntent: false,
        batteryOptimization: false,
        camera: false,
        audioStorage: false,
      );
    } on PlatformException {
      return const AndroidPermissionStatusSnapshot(
        notifications: false,
        exactAlarm: false,
        fullScreenIntent: false,
        batteryOptimization: false,
        camera: false,
        audioStorage: false,
      );
    }
  }

  Future<bool> requestNotificationPermission() =>
      _invokeBool('requestNotificationPermission', webDefault: true);

  Future<bool> requestCameraPermission() =>
      _invokeBool('requestCameraPermission', webDefault: true);

  Future<bool> requestAudioStoragePermission() =>
      _invokeBool('requestAudioStoragePermission', webDefault: true);

  Future<bool> openPermissionSettings(String permissionType) async {
    if (kIsWeb) return false;
    try {
      final opened = await _channel.invokeMethod<bool>(
        'openPermissionSettings',
        <String, Object?>{'type': permissionType},
      );
      return opened ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> openAppDetailsSettings() =>
      _invokeBool('openAppDetailsSettings', webDefault: false);

  Future<bool> _invokeBool(String method, {required bool webDefault}) async {
    if (kIsWeb) return webDefault;
    try {
      final result = await _channel.invokeMethod<bool>(method);
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
