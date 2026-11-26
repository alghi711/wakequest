import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';

/// Immutable UI state model for a full-screen ringing alarm session.
class AlarmRingSession {
  const AlarmRingSession({
    required this.alarm,
    required this.triggeredAt,
    this.snoozeUsed = 0,
    this.currentVolumePercent = 40,
    this.isSoundPlaying = true,
    this.isVibrating = true,
    this.currentChallengeIndex = 0,
  });

  final Alarm alarm;
  final DateTime triggeredAt;
  final int snoozeUsed;
  final int currentVolumePercent;
  final bool isSoundPlaying;
  final bool isVibrating;
  final int currentChallengeIndex;

  factory AlarmRingSession.fromAlarm(Alarm alarm, {DateTime? now}) {
    final triggerTime = now ?? DateTime.now();
    return AlarmRingSession(
      alarm: alarm,
      triggeredAt: triggerTime,
      snoozeUsed: 0,
      currentVolumePercent:
          alarm.gentleWakeEnabled ? alarm.volumeStart : alarm.volumeMax,
      isSoundPlaying: true,
      isVibrating: alarm.vibrationPattern != 'OFF',
    );
  }

  /// Deterministic mock ringing session for standalone UI preview & testing.
  factory AlarmRingSession.mockSample({DateTime? now}) {
    final triggerTime = now ?? DateTime(2026, 11, 26, 5, 30, 0);
    return AlarmRingSession.fromAlarm(
      Alarm(
        id: 101,
        label: 'Bangun Subuh & Olahraga',
        hour: triggerTime.hour,
        minute: triggerTime.minute,
        daysOfWeek: const [1, 2, 3, 4, 5],
        repeatEnabled: true,
        enabled: true,
        soundSource: 'BUNDLED',
        soundUri: 'sunrise_chime',
        vibrationPattern: 'STANDARD',
        gentleWakeEnabled: true,
        volumeStart: 20,
        volumeMax: 80,
        snoozeDurationMin: 5,
        snoozeMax: 3,
        wakeupCheckDelayMin: 5,
        challenges: const [
          AlarmChallengeConfig(
            id: 1,
            type: ChallengeType.math,
            difficulty: ChallengeDifficulty.medium,
            sequenceOrder: 1,
          ),
          AlarmChallengeConfig(
            id: 2,
            type: ChallengeType.typing,
            difficulty: ChallengeDifficulty.easy,
            sequenceOrder: 2,
          ),
        ],
        createdAt: triggerTime.subtract(const Duration(days: 1)),
        updatedAt: triggerTime.subtract(const Duration(hours: 2)),
      ),
      now: triggerTime,
    );
  }

  List<AlarmChallengeConfig> get orderedChallenges {
    final list = List<AlarmChallengeConfig>.from(alarm.challenges)
      ..sort((a, b) => a.sequenceOrder.compareTo(b.sequenceOrder));
    return List<AlarmChallengeConfig>.unmodifiable(list);
  }

  bool get hasChallenges => alarm.challenges.isNotEmpty;
  int get challengeCount => alarm.challenges.length;

  int get remainingSnoozes =>
      (alarm.snoozeMax - snoozeUsed).clamp(0, alarm.snoozeMax);

  bool get canSnooze => alarm.snoozeMax > 0 && snoozeUsed < alarm.snoozeMax;

  String get soundLabel => alarm.soundDisplayName;
  String get vibrationLabel => alarm.vibrationDisplayName;

  static String formatClockHm(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  static String formatSeconds(DateTime dt) =>
      dt.second.toString().padLeft(2, '0');

  static String formatDateIndonesian(DateTime dt) {
    const dayNames = <int, String>{
      1: 'Senin',
      2: 'Selasa',
      3: 'Rabu',
      4: 'Kamis',
      5: 'Jumat',
      6: 'Sabtu',
      7: 'Minggu',
    };
    const monthNames = <int, String>{
      1: 'Januari',
      2: 'Februari',
      3: 'Maret',
      4: 'April',
      5: 'Mei',
      6: 'Juni',
      7: 'Juli',
      8: 'Agustus',
      9: 'September',
      10: 'Oktober',
      11: 'November',
      12: 'Desember',
    };
    final day = dayNames[dt.weekday] ?? 'Hari';
    final month = monthNames[dt.month] ?? '';
    return '$day, ${dt.day} $month ${dt.year}';
  }

  AlarmRingSession copyWith({
    Alarm? alarm,
    DateTime? triggeredAt,
    int? snoozeUsed,
    int? currentVolumePercent,
    bool? isSoundPlaying,
    bool? isVibrating,
    int? currentChallengeIndex,
  }) {
    return AlarmRingSession(
      alarm: alarm ?? this.alarm,
      triggeredAt: triggeredAt ?? this.triggeredAt,
      snoozeUsed: snoozeUsed ?? this.snoozeUsed,
      currentVolumePercent: currentVolumePercent ?? this.currentVolumePercent,
      isSoundPlaying: isSoundPlaying ?? this.isSoundPlaying,
      isVibrating: isVibrating ?? this.isVibrating,
      currentChallengeIndex:
          currentChallengeIndex ?? this.currentChallengeIndex,
    );
  }
}
