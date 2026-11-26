import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:wakequest/core/services/alarm_settings_service.dart';
import 'package:wakequest/core/services/native_alarm_scheduler.dart';

/// Immutable, mathematically bounded Gentle Wake volume ramp schedule.
/// Guarantees alarm audio starts gently and NEVER exceeds the global safe limit.
class GentleWakeRampPlan {
  const GentleWakeRampPlan({
    required this.gentleWakeEnabled,
    required this.startPercent,
    required this.safeCeilingPercent,
    required this.rampDurationSeconds,
    required this.stepIntervalSeconds,
    required this.steps,
  });

  static const int absoluteMinPercent = 5;
  static const int absoluteSafeHardCap = 95;

  final bool gentleWakeEnabled;
  final int startPercent;
  final int safeCeilingPercent;
  final int rampDurationSeconds;
  final int stepIntervalSeconds;
  final List<int> steps;

  /// Builds a safe volume plan enforcing both per-alarm and global safe volume caps.
  factory GentleWakeRampPlan.create({
    required bool gentleWakeEnabled,
    required int requestedStartPercent,
    required int requestedMaxPercent,
    required int globalSafeLimitPercent,
    int rampDurationSeconds = 30,
    int stepIntervalSeconds = 3,
  }) {
    final boundedGlobal =
        globalSafeLimitPercent.clamp(20, absoluteSafeHardCap);
    final ceiling = min(
      requestedMaxPercent.clamp(10, absoluteSafeHardCap),
      boundedGlobal,
    );
    final start = min(
      requestedStartPercent.clamp(absoluteMinPercent, absoluteSafeHardCap),
      ceiling,
    );

    if (!gentleWakeEnabled || start >= ceiling) {
      return GentleWakeRampPlan(
        gentleWakeEnabled: gentleWakeEnabled,
        startPercent: ceiling,
        safeCeilingPercent: ceiling,
        rampDurationSeconds: 0,
        stepIntervalSeconds: max(1, stepIntervalSeconds),
        steps: List<int>.unmodifiable(<int>[ceiling]),
      );
    }

    final safeInterval = max(1, stepIntervalSeconds);
    final safeDuration = max(safeInterval, rampDurationSeconds);
    final totalSteps = max(1, (safeDuration / safeInterval).ceil());
    final curve = <int>[];
    for (var i = 0; i <= totalSteps; i++) {
      final ratio = i / totalSteps;
      final value = (start + ((ceiling - start) * ratio).round())
          .clamp(start, ceiling);
      if (curve.isEmpty || curve.last != value || i == totalSteps) {
        curve.add(value);
      }
    }

    return GentleWakeRampPlan(
      gentleWakeEnabled: true,
      startPercent: start,
      safeCeilingPercent: ceiling,
      rampDurationSeconds: safeDuration,
      stepIntervalSeconds: safeInterval,
      steps: List<int>.unmodifiable(curve),
    );
  }

  factory GentleWakeRampPlan.fromRuntimeSettings(
    AlarmRuntimeSettings settings, {
    int rampDurationSeconds = 30,
    int stepIntervalSeconds = 3,
  }) {
    return GentleWakeRampPlan.create(
      gentleWakeEnabled: settings.gentleWakeEnabled,
      requestedStartPercent: settings.effectiveVolumeStart,
      requestedMaxPercent: settings.effectiveVolumeMax,
      globalSafeLimitPercent: settings.appSettings.safeVolumeLimit,
      rampDurationSeconds: rampDurationSeconds,
      stepIntervalSeconds: stepIntervalSeconds,
    );
  }

  /// Computes safe volume percentage at [elapsed] time since ringing began.
  int volumeAtElapsed(Duration elapsed) {
    if (!gentleWakeEnabled || rampDurationSeconds <= 0) {
      return safeCeilingPercent;
    }
    if (elapsed <= Duration.zero) return startPercent;
    final ratio = (elapsed.inMilliseconds / (rampDurationSeconds * 1000))
        .clamp(0.0, 1.0);
    return (startPercent + ((safeCeilingPercent - startPercent) * ratio).round())
        .clamp(startPercent, safeCeilingPercent);
  }
}

/// Snapshot of native Android Gentle Wake volume ramp state.
class NativeGentleWakeStatus {
  const NativeGentleWakeStatus({
    required this.active,
    required this.gentleWakeEnabled,
    required this.currentVolumePercent,
    required this.startVolumePercent,
    required this.maxSafeVolumePercent,
    required this.paused,
  });

  final bool active;
  final bool gentleWakeEnabled;
  final int currentVolumePercent;
  final int startVolumePercent;
  final int maxSafeVolumePercent;
  final bool paused;
}

/// Controls gradual safe alarm volume ramping and synchronizes pause/resume
/// state with Android's [AlarmForegroundService].
class GentleWakeVolumeController extends ChangeNotifier {
  GentleWakeVolumeController({
    required this.plan,
    MethodChannel? channel,
  })  : _channel = channel ?? NativeAlarmScheduler.defaultChannel,
        _currentStepIndex = 0,
        _currentVolumePercent = plan.startPercent;

  final GentleWakeRampPlan plan;
  final MethodChannel _channel;

  Timer? _timer;
  int _currentStepIndex;
  int _currentVolumePercent;
  bool _isRunning = false;
  bool _isPaused = false;

  int get currentVolumePercent => _currentVolumePercent;
  int get safeCeilingPercent => plan.safeCeilingPercent;
  bool get isRunning => _isRunning;
  bool get isPaused => _isPaused;
  bool get reachedSafeCeiling => _currentVolumePercent >= plan.safeCeilingPercent;

  double get progress {
    final span = plan.safeCeilingPercent - plan.startPercent;
    if (span <= 0) return 1.0;
    return ((_currentVolumePercent - plan.startPercent) / span).clamp(0.0, 1.0);
  }

  void start() {
    _timer?.cancel();
    _isRunning = true;
    _isPaused = false;
    _currentStepIndex = 0;
    _currentVolumePercent = plan.steps.first;
    notifyListeners();

    if (plan.gentleWakeEnabled && !reachedSafeCeiling) {
      _timer = Timer.periodic(
        Duration(seconds: plan.stepIntervalSeconds),
        (_) => stepForward(),
      );
    }
  }

  /// Advances the volume ramp by one safe step. Returns the new volume percent.
  int stepForward() {
    if (!_isRunning || _isPaused || reachedSafeCeiling) {
      return _currentVolumePercent;
    }
    if (_currentStepIndex + 1 < plan.steps.length) {
      _currentStepIndex++;
      _currentVolumePercent = plan.steps[_currentStepIndex];
    } else {
      _currentVolumePercent = plan.safeCeilingPercent;
    }
    if (reachedSafeCeiling) {
      _timer?.cancel();
      _timer = null;
    }
    notifyListeners();
    return _currentVolumePercent;
  }

  Future<void> pause() async {
    if (!_isRunning || _isPaused) return;
    _isPaused = true;
    _timer?.cancel();
    _timer = null;
    notifyListeners();
    await _syncNativePause(true);
  }

  Future<void> resume() async {
    if (!_isRunning || !_isPaused) return;
    _isPaused = false;
    notifyListeners();
    await _syncNativePause(false);
    if (plan.gentleWakeEnabled && !reachedSafeCeiling) {
      _timer = Timer.periodic(
        Duration(seconds: plan.stepIntervalSeconds),
        (_) => stepForward(),
      );
    }
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _isRunning = false;
    _isPaused = false;
    notifyListeners();
  }

  Future<NativeGentleWakeStatus?> fetchNativeStatus() async {
    if (kIsWeb) return null;
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'getGentleWakeStatus',
      );
      if (raw == null) return null;
      return NativeGentleWakeStatus(
        active: raw['active'] as bool? ?? false,
        gentleWakeEnabled: raw['gentleWakeEnabled'] as bool? ?? false,
        currentVolumePercent: raw['currentVolumePercent'] as int? ?? 0,
        startVolumePercent: raw['startVolumePercent'] as int? ?? 20,
        maxSafeVolumePercent: raw['maxSafeVolumePercent'] as int? ?? 80,
        paused: raw['paused'] as bool? ?? false,
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<void> _syncNativePause(bool paused) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<bool>(
        'setGentleWakePaused',
        <String, Object?>{'paused': paused},
      );
    } on MissingPluginException {
      // Ignored in tests or non-Android runtimes.
    } on PlatformException {
      // Non-fatal; Flutter timer state remains consistent.
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
