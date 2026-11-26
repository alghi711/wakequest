import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';

class QuickAlarmDraft {
  const QuickAlarmDraft({
    required this.durationMinutes,
    this.label = '',
    this.enableMathChallenge = true,
    this.soundSource = 'BUNDLED',
    this.soundUri = 'sunrise_chime',
    this.vibrationPattern = 'STANDARD',
  });

  static const int minDurationMinutes = 1;
  static const int maxDurationMinutes = 23 * 60 + 59;

  final int durationMinutes;
  final String label;
  final bool enableMathChallenge;
  final String soundSource;
  final String soundUri;
  final String vibrationPattern;

  bool get isValid =>
      durationMinutes >= minDurationMinutes &&
      durationMinutes <= maxDurationMinutes;

  DateTime computeTargetTime(DateTime reference) {
    final normalizedRef = DateTime(
      reference.year,
      reference.month,
      reference.day,
      reference.hour,
      reference.minute,
    );
    return normalizedRef.add(Duration(minutes: durationMinutes));
  }

  String get formattedDuration {
    if (durationMinutes <= 0) return '0 menit';
    final h = durationMinutes ~/ 60;
    final m = durationMinutes % 60;
    if (h > 0 && m > 0) return '$h jam $m menit';
    if (h > 0) return '$h jam';
    return '$m menit';
  }

  String get effectiveLabel {
    final trimmed = label.trim();
    if (trimmed.isNotEmpty) return trimmed;
    return 'Quick Alarm ($formattedDuration)';
  }

  Alarm toAlarm(DateTime reference) {
    final exactTarget = reference.add(Duration(minutes: durationMinutes));
    final displayTarget = computeTargetTime(reference);
    return Alarm(
      id: 0,
      label: effectiveLabel,
      hour: displayTarget.hour,
      minute: displayTarget.minute,
      daysOfWeek: const <int>[],
      repeatEnabled: false,
      enabled: true,
      soundSource: soundSource,
      soundUri: soundUri,
      vibrationPattern: vibrationPattern,
      gentleWakeEnabled: false,
      volumeStart: 40,
      volumeMax: 80,
      snoozeDurationMin: 3,
      snoozeMax: 1,
      wakeupCheckDelayMin: 0,
      quickAlarm: true,
      quickTargetAt: exactTarget,
      challenges: enableMathChallenge
          ? const [
              AlarmChallengeConfig(
                id: 0,
                type: ChallengeType.math,
                difficulty: ChallengeDifficulty.easy,
                sequenceOrder: 1,
              ),
            ]
          : const <AlarmChallengeConfig>[],
      createdAt: reference,
      updatedAt: reference,
    );
  }
}

class QuickAlarmRecord {
  const QuickAlarmRecord({
    required this.alarm,
    required this.targetTime,
  });

  final Alarm alarm;
  final DateTime targetTime;

  Duration remaining(DateTime reference) {
    final diff = targetTime.difference(reference);
    return diff.isNegative ? Duration.zero : diff;
  }

  bool isExpired(DateTime reference) => !targetTime.isAfter(reference);
}
