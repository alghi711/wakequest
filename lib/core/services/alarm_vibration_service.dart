import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:wakequest/core/services/native_alarm_scheduler.dart';

/// Canonical vibration waveform definitions shared across Alarm settings and ringing.
class AlarmVibrationPatternSpec {
  const AlarmVibrationPatternSpec({
    required this.code,
    required this.displayName,
    required this.timingsMs,
  });

  final String code;
  final String displayName;
  final List<int> timingsMs;

  bool get isOff => code == 'OFF' || timingsMs.isEmpty;

  static const AlarmVibrationPatternSpec standard = AlarmVibrationPatternSpec(
    code: 'STANDARD',
    displayName: 'Standar',
    timingsMs: <int>[0, 500, 500],
  );

  static const AlarmVibrationPatternSpec strong = AlarmVibrationPatternSpec(
    code: 'STRONG',
    displayName: 'Kuat',
    timingsMs: <int>[0, 800, 300],
  );

  static const AlarmVibrationPatternSpec heartbeat = AlarmVibrationPatternSpec(
    code: 'HEARTBEAT',
    displayName: 'Detak Jantung',
    timingsMs: <int>[0, 200, 150, 200, 700],
  );

  static const AlarmVibrationPatternSpec pulse = AlarmVibrationPatternSpec(
    code: 'PULSE',
    displayName: 'Pulsa Cepat',
    timingsMs: <int>[0, 250, 250, 250, 500],
  );

  static const AlarmVibrationPatternSpec off = AlarmVibrationPatternSpec(
    code: 'OFF',
    displayName: 'Mati',
    timingsMs: <int>[],
  );

  static const List<AlarmVibrationPatternSpec> all = <AlarmVibrationPatternSpec>[
    standard,
    strong,
    heartbeat,
    pulse,
    off,
  ];

  static AlarmVibrationPatternSpec resolve(String? rawCode) {
    final normalized = (rawCode ?? '').trim().toUpperCase();
    for (final spec in all) {
      if (spec.code == normalized) return spec;
    }
    return standard;
  }
}

class AlarmVibrationStatus {
  const AlarmVibrationStatus({
    required this.isVibrating,
    required this.patternCode,
  });

  final bool isVibrating;
  final String patternCode;
}

/// Manages starting, previewing, and reliably stopping native Android alarm vibration.
class AlarmVibrationService {
  const AlarmVibrationService({MethodChannel? channel})
      : _channel = channel ?? NativeAlarmScheduler.defaultChannel;

  final MethodChannel _channel;

  Future<bool> startVibration(String patternCode) async {
    final spec = AlarmVibrationPatternSpec.resolve(patternCode);
    if (spec.isOff) {
      await stopVibration();
      return false;
    }
    if (kIsWeb) return false;
    try {
      final started = await _channel.invokeMethod<bool>(
        'startAlarmVibration',
        <String, Object?>{'pattern': spec.code, 'repeat': true},
      );
      return started ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> previewPattern(String patternCode) async {
    final spec = AlarmVibrationPatternSpec.resolve(patternCode);
    if (spec.isOff) {
      await stopVibration();
      return false;
    }
    if (kIsWeb) return false;
    try {
      final started = await _channel.invokeMethod<bool>(
        'startAlarmVibration',
        <String, Object?>{'pattern': spec.code, 'repeat': false},
      );
      return started ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Stops active vibration immediately (used on dismiss, snooze, or Emergency Stop).
  Future<bool> stopVibration() async {
    if (kIsWeb) return true;
    try {
      final stopped = await _channel.invokeMethod<bool>('stopAlarmVibration');
      return stopped ?? true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<AlarmVibrationStatus> getStatus() async {
    if (kIsWeb) {
      return const AlarmVibrationStatus(isVibrating: false, patternCode: 'OFF');
    }
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'getVibrationStatus',
      );
      return AlarmVibrationStatus(
        isVibrating: raw?['isVibrating'] as bool? ?? false,
        patternCode: raw?['pattern'] as String? ?? 'OFF',
      );
    } on MissingPluginException {
      return const AlarmVibrationStatus(isVibrating: false, patternCode: 'OFF');
    } on PlatformException {
      return const AlarmVibrationStatus(isVibrating: false, patternCode: 'OFF');
    }
  }
}
