import 'package:flutter/foundation.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_log.dart';
import 'package:wakequest/core/services/alarm_overlay_safety_service.dart';
import 'package:wakequest/core/services/challenges/combination_alarm_stop_service.dart';
import 'package:wakequest/core/services/challenges/sequential_challenge_executor.dart';
import 'package:wakequest/core/services/emergency_stop_service.dart';

class AlarmRuntimeEmergencyOutcome {
  const AlarmRuntimeEmergencyOutcome({
    required this.stopped,
    required this.abortedChallengeChain,
    required this.windowFlagsReleased,
    required this.stoppedAt,
    this.log,
  });

  final bool stopped;
  final bool abortedChallengeChain;
  final bool windowFlagsReleased;
  final DateTime stoppedAt;
  final AlarmLog? log;
}

/// Runtime controller guaranteeing an always-available, idempotent Emergency Stop
/// across every stage of an active alarm (ringing, multi-challenge combination,
/// or lock-screen overlay) without ever requiring challenge completion.
class AlarmRuntimeEmergencyController extends ChangeNotifier {
  AlarmRuntimeEmergencyController({
    required this.emergencyStopService,
    this.combinationStopService,
    AlarmOverlaySafetyService? overlaySafetyService,
    DateTime Function()? nowProvider,
  })  : _overlaySafetyService =
            overlaySafetyService ?? const AlarmOverlaySafetyService(),
        _nowProvider = nowProvider ?? DateTime.now;

  final EmergencyStopService emergencyStopService;
  final CombinationAlarmStopService? combinationStopService;
  final AlarmOverlaySafetyService _overlaySafetyService;
  final DateTime Function() _nowProvider;

  Alarm? _activeAlarm;
  int? _activeLogId;
  SequentialExecutionState? _activeExecutionState;
  AlarmRuntimeEmergencyOutcome? _lastOutcome;
  bool _inFlight = false;

  /// Hard safety invariant: Emergency Stop is unconditionally available at all times.
  bool get isEmergencyStopAvailable => true;

  bool get hasTriggered => _lastOutcome != null;
  AlarmRuntimeEmergencyOutcome? get lastOutcome => _lastOutcome;
  Alarm? get activeAlarm => _activeAlarm;

  void attachSession({
    required Alarm alarm,
    int? alarmLogId,
    SequentialExecutionState? executionState,
  }) {
    _activeAlarm = alarm;
    _activeLogId = alarmLogId ?? executionState?.alarmLogId;
    _activeExecutionState = executionState;
    _lastOutcome = null;
    notifyListeners();
  }

  void updateExecutionState(SequentialExecutionState executionState) {
    _activeExecutionState = executionState;
    _activeLogId = executionState.alarmLogId;
    notifyListeners();
  }

  /// Immediately silences active alarm audio/vibration, aborts any running
  /// challenge combination, releases lock-screen window flags, and logs the event.
  /// Idempotent against rapid double taps.
  Future<AlarmRuntimeEmergencyOutcome> invokeEmergencyStop({
    Alarm? alarmOverride,
    int snoozeCount = 0,
    int challengeAttempts = 0,
    int finalVolumePercent = 0,
  }) async {
    if (_lastOutcome != null) {
      return _lastOutcome!;
    }
    if (_inFlight) {
      // Wait for safety flags release and return immediate acknowledgement
      await _overlaySafetyService.releaseAlarmWindowFlags();
      return AlarmRuntimeEmergencyOutcome(
        stopped: true,
        abortedChallengeChain: _activeExecutionState != null,
        windowFlagsReleased: true,
        stoppedAt: _nowProvider(),
      );
    }

    _inFlight = true;
    try {
      final targetAlarm = alarmOverride ?? _activeAlarm;
      final now = _nowProvider();
      AlarmLog? persistedLog;
      var abortedChain = false;

      if (targetAlarm != null) {
        if (_activeExecutionState != null && combinationStopService != null) {
          final outcome = await combinationStopService!.stopWithEmergency(
            alarm: targetAlarm,
            executionState: _activeExecutionState!,
            snoozeCount: snoozeCount,
            finalVolumePercent: finalVolumePercent,
          );
          persistedLog = outcome.dismissalResult?.log;
          abortedChain = true;
        } else {
          final result = await emergencyStopService.triggerEmergencyStop(
            alarm: targetAlarm,
            activeLogId: _activeLogId,
            snoozeCount: snoozeCount,
            challengeAttempts: challengeAttempts,
            finalVolumePercent: finalVolumePercent,
          );
          persistedLog = result.log;
        }
      }

      final released = await _overlaySafetyService.releaseAlarmWindowFlags();
      final outcome = AlarmRuntimeEmergencyOutcome(
        stopped: true,
        abortedChallengeChain: abortedChain,
        windowFlagsReleased: released,
        stoppedAt: now,
        log: persistedLog,
      );
      _lastOutcome = outcome;
      notifyListeners();
      return outcome;
    } finally {
      _inFlight = false;
    }
  }

  Future<AlarmLog?> reconcileBackgroundEmergencyStop() {
    return emergencyStopService.syncPendingNotificationEmergencyStop();
  }
}
