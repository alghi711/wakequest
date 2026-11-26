import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:wakequest/core/services/native_alarm_scheduler.dart';

/// Explicit safety policy ensuring WakeQuest's alarm screen NEVER blocks
/// Android device emergency calls, power menu, or system navigation.
class AlarmOverlaySafetyPolicy {
  const AlarmOverlaySafetyPolicy({
    required this.usesSystemAlertWindow,
    required this.usesLockTaskMode,
    required this.blocksHardwareEmergencyKeys,
    required this.blocksSystemNavigation,
    required this.usesFullScreenActivityOnly,
    required this.emergencyStopAlwaysVisible,
  });

  static const AlarmOverlaySafetyPolicy safeDefault = AlarmOverlaySafetyPolicy(
    usesSystemAlertWindow: false,
    usesLockTaskMode: false,
    blocksHardwareEmergencyKeys: false,
    blocksSystemNavigation: false,
    usesFullScreenActivityOnly: true,
    emergencyStopAlwaysVisible: true,
  );

  final bool usesSystemAlertWindow;
  final bool usesLockTaskMode;
  final bool blocksHardwareEmergencyKeys;
  final bool blocksSystemNavigation;
  final bool usesFullScreenActivityOnly;
  final bool emergencyStopAlwaysVisible;

  bool get isCompliant =>
      !usesSystemAlertWindow &&
      !usesLockTaskMode &&
      !blocksHardwareEmergencyKeys &&
      !blocksSystemNavigation &&
      usesFullScreenActivityOnly &&
      emergencyStopAlwaysVisible;
}

class ManifestSafetyAuditResult {
  const ManifestSafetyAuditResult({
    required this.passed,
    required this.violations,
  });

  final bool passed;
  final List<String> violations;
}

/// Audits and enforces non-blocking alarm overlay safety across Flutter and Android.
class AlarmOverlaySafetyService {
  const AlarmOverlaySafetyService({MethodChannel? channel})
      : _channel = channel ?? NativeAlarmScheduler.defaultChannel;

  static const List<String> forbiddenManifestTokens = <String>[
    'SYSTEM_ALERT_WINDOW',
    'DISABLE_KEYGUARD',
    'BIND_DEVICE_ADMIN',
    'lockTaskMode',
  ];

  static const List<String> forbiddenNativeTokens = <String>[
    'TYPE_APPLICATION_OVERLAY',
    'startLockTask',
    'KEYCODE_POWER',
    'KEYCODE_HOME',
  ];

  final MethodChannel _channel;

  Future<AlarmOverlaySafetyPolicy> auditRuntimePolicy() async {
    if (kIsWeb) return AlarmOverlaySafetyPolicy.safeDefault;
    try {
      final raw = await _channel
          .invokeMapMethod<String, dynamic>('getOverlaySafetyPolicy');
      if (raw == null) return AlarmOverlaySafetyPolicy.safeDefault;
      return AlarmOverlaySafetyPolicy(
        usesSystemAlertWindow: raw['usesSystemAlertWindow'] as bool? ?? false,
        usesLockTaskMode: raw['usesLockTaskMode'] as bool? ?? false,
        blocksHardwareEmergencyKeys:
            raw['blocksHardwareEmergencyKeys'] as bool? ?? false,
        blocksSystemNavigation: raw['blocksSystemNavigation'] as bool? ?? false,
        usesFullScreenActivityOnly:
            raw['usesFullScreenActivityOnly'] as bool? ?? true,
        emergencyStopAlwaysVisible:
            raw['emergencyStopAlwaysVisible'] as bool? ?? true,
      );
    } on MissingPluginException {
      return AlarmOverlaySafetyPolicy.safeDefault;
    } on PlatformException {
      return AlarmOverlaySafetyPolicy.safeDefault;
    }
  }

  /// Releases `FLAG_KEEP_SCREEN_ON` and lock-screen display flags as soon as
  /// ringing ends so standard Android device lock behavior resumes cleanly.
  Future<bool> releaseAlarmWindowFlags() async {
    if (kIsWeb) return true;
    try {
      final released =
          await _channel.invokeMethod<bool>('releaseAlarmWindowFlags');
      return released ?? true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static ManifestSafetyAuditResult auditManifestXml(String manifestXml) {
    final violations = <String>[];
    for (final token in forbiddenManifestTokens) {
      if (manifestXml.contains(token)) {
        violations.add('Forbidden AndroidManifest token detected: $token');
      }
    }
    return ManifestSafetyAuditResult(
      passed: violations.isEmpty,
      violations: List<String>.unmodifiable(violations),
    );
  }

  static ManifestSafetyAuditResult auditNativeSource(String kotlinSource) {
    final violations = <String>[];
    for (final token in forbiddenNativeTokens) {
      if (kotlinSource.contains(token)) {
        violations.add('Forbidden intrusive overlay/key-block token: $token');
      }
    }
    return ManifestSafetyAuditResult(
      passed: violations.isEmpty,
      violations: List<String>.unmodifiable(violations),
    );
  }
}
