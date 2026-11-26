import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/models/alarm_targets.dart';

class AlarmCountdown {
  const AlarmCountdown({
    required this.targetTime,
    required this.days,
    required this.hours,
    required this.minutes,
    required this.seconds,
  });

  final DateTime targetTime;
  final int days;
  final int hours;
  final int minutes;
  final int seconds;

  String get shortText {
    final parts = <String>[];
    if (days > 0) parts.add('$days hari');
    if (hours > 0) parts.add('$hours jam');
    if (minutes > 0 || (days == 0 && hours == 0)) {
      parts.add('$minutes menit');
    }
    return 'Dalam ${parts.join(' ')}';
  }

  String get detailedText {
    if (days > 0) {
      return '$days hari $hours jam $minutes menit lagi';
    }
    if (hours > 0) {
      return '$hours jam $minutes menit lagi';
    }
    if (minutes > 0) {
      return '$minutes menit $seconds detik lagi';
    }
    return '$seconds detik lagi';
  }

  String targetScheduleLabel(DateTime reference) {
    final refDate = DateTime(reference.year, reference.month, reference.day);
    final tgtDate = DateTime(targetTime.year, targetTime.month, targetTime.day);
    final dayDiff = tgtDate.difference(refDate).inDays;

    const fullDayNames = <int, String>{
      1: 'Senin',
      2: 'Selasa',
      3: 'Rabu',
      4: 'Kamis',
      5: 'Jumat',
      6: 'Sabtu',
      7: 'Minggu',
    };

    if (dayDiff == 0) return 'Hari ini';
    if (dayDiff == 1) return 'Besok';
    return fullDayNames[targetTime.weekday] ?? '';
  }
}

class Alarm {
  const Alarm({
    required this.id,
    required this.label,
    required this.hour,
    required this.minute,
    this.daysOfWeek = const <int>[],
    this.repeatEnabled = false,
    this.enabled = true,
    this.soundSource = 'BUNDLED',
    this.soundUri = 'sunrise_chime',
    this.vibrationPattern = 'STANDARD',
    this.gentleWakeEnabled = true,
    this.volumeStart = 20,
    this.volumeMax = 80,
    this.snoozeDurationMin = 5,
    this.snoozeMax = 3,
    this.wakeupCheckDelayMin = 0,
    this.quickAlarm = false,
    this.quickTargetAt,
    this.challenges = const <AlarmChallengeConfig>[],
    this.qrTargets = const <QrTargetConfig>[],
    this.photoTargets = const <PhotoTargetConfig>[],
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final String label;
  final int hour;
  final int minute;

  /// ISO weekday numbers: 1 (Senin) through 7 (Minggu).
  final List<int> daysOfWeek;
  final bool repeatEnabled;
  final bool enabled;
  final String soundSource;
  final String? soundUri;
  final String vibrationPattern;
  final bool gentleWakeEnabled;
  final int volumeStart;
  final int volumeMax;
  final int snoozeDurationMin;
  final int snoozeMax;
  final int wakeupCheckDelayMin;
  final bool quickAlarm;
  final DateTime? quickTargetAt;
  final List<AlarmChallengeConfig> challenges;
  final List<QrTargetConfig> qrTargets;
  final List<PhotoTargetConfig> photoTargets;
  final DateTime createdAt;
  final DateTime updatedAt;

  static const Map<int, String> dayShortLabels = {
    1: 'Sen',
    2: 'Sel',
    3: 'Rab',
    4: 'Kam',
    5: 'Jum',
    6: 'Sab',
    7: 'Min',
  };

  static const Map<int, String> daySingleLetters = {
    1: 'S',
    2: 'S',
    3: 'R',
    4: 'K',
    5: 'J',
    6: 'S',
    7: 'M',
  };

  static const Map<String, String> bundledSoundLabels = {
    'sunrise_chime': 'Sunrise Chime',
    'morning_breeze': 'Morning Breeze',
    'classic_bell': 'Classic Bell',
    'energetic_pulse': 'Energetic Pulse',
  };

  static const Map<String, String> vibrationLabels = {
    'OFF': 'Tanpa Getar',
    'STANDARD': 'Getar Standar',
    'HEARTBEAT': 'Pola Detak',
    'STRONG': 'Getar Kuat',
  };

  String get soundDisplayName {
    if (soundSource == 'FILE' && soundUri != null && soundUri!.isNotEmpty) {
      final segments = soundUri!.split('/');
      return segments.isNotEmpty ? segments.last : 'Audio Kustom';
    }
    return bundledSoundLabels[soundUri] ?? 'Sunrise Chime';
  }

  String get vibrationDisplayName =>
      vibrationLabels[vibrationPattern] ?? 'Getar Standar';

  String get formattedTime {
    final hh = hour.toString().padLeft(2, '0');
    final mm = minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  String get displayLabel {
    final trimmed = label.trim();
    if (trimmed.isNotEmpty) return trimmed;
    return quickAlarm ? 'Quick Alarm' : 'Alarm';
  }

  String get daysSummary {
    if (quickAlarm) return 'Alarm Cepat · Sekali';
    if (!repeatEnabled || daysOfWeek.isEmpty) return 'Sekali';

    final sorted = daysOfWeek.toSet().toList()..sort();
    if (sorted.length == 7) return 'Setiap hari';
    if (sorted.length == 5 &&
        sorted.first == 1 &&
        sorted.last == 5) {
      return 'Hari kerja (Sen–Jum)';
    }
    if (sorted.length == 2 && sorted.contains(6) && sorted.contains(7)) {
      return 'Akhir pekan (Sab–Min)';
    }
    return sorted.map((d) => dayShortLabels[d] ?? '').join(', ');
  }

  DateTime? nextTriggerDateTime([DateTime? reference]) {
    if (!enabled) return null;
    final now = reference ?? DateTime.now();
    if (quickAlarm && quickTargetAt != null) {
      return quickTargetAt!.isAfter(now) ? quickTargetAt : null;
    }
    final todayCandidate = DateTime(
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    if (!repeatEnabled || daysOfWeek.isEmpty) {
      if (todayCandidate.isAfter(now)) {
        return todayCandidate;
      }
      return todayCandidate.add(const Duration(days: 1));
    }

    final validDays = daysOfWeek.toSet();
    for (var offset = 0; offset <= 7; offset++) {
      final candidate = todayCandidate.add(Duration(days: offset));
      if (validDays.contains(candidate.weekday) && candidate.isAfter(now)) {
        return candidate;
      }
    }
    return null;
  }

  AlarmCountdown? countdown([DateTime? reference]) {
    final next = nextTriggerDateTime(reference);
    if (next == null) return null;

    final now = reference ?? DateTime.now();
    final diff = next.difference(now);
    final totalSeconds = diff.inSeconds < 0 ? 0 : diff.inSeconds;

    final days = totalSeconds ~/ 86400;
    final hours = (totalSeconds % 86400) ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;

    return AlarmCountdown(
      targetTime: next,
      days: days,
      hours: hours,
      minutes: minutes,
      seconds: seconds,
    );
  }

  String countdownText([DateTime? reference]) {
    final cd = countdown(reference);
    if (cd == null) return 'Nonaktif';

    final next = cd.targetTime;
    final now = reference ?? DateTime.now();
    final diff = next.difference(now);
    final totalMinutes = (diff.inSeconds / 60).ceil().clamp(1, 10080);

    final days = totalMinutes ~/ (24 * 60);
    final hours = (totalMinutes % (24 * 60)) ~/ 60;
    final mins = totalMinutes % 60;

    final parts = <String>[];
    if (days > 0) parts.add('$days hari');
    if (hours > 0) parts.add('$hours jam');
    if (mins > 0 || parts.isEmpty) parts.add('$mins menit');
    return 'Dalam ${parts.join(' ')}';
  }

  Alarm copyWith({
    int? id,
    String? label,
    int? hour,
    int? minute,
    List<int>? daysOfWeek,
    bool? repeatEnabled,
    bool? enabled,
    String? soundSource,
    String? soundUri,
    String? vibrationPattern,
    bool? gentleWakeEnabled,
    int? volumeStart,
    int? volumeMax,
    int? snoozeDurationMin,
    int? snoozeMax,
    int? wakeupCheckDelayMin,
    bool? quickAlarm,
    DateTime? quickTargetAt,
    bool clearQuickTargetAt = false,
    List<AlarmChallengeConfig>? challenges,
    List<QrTargetConfig>? qrTargets,
    List<PhotoTargetConfig>? photoTargets,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Alarm(
      id: id ?? this.id,
      label: label ?? this.label,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      daysOfWeek: daysOfWeek ?? this.daysOfWeek,
      repeatEnabled: repeatEnabled ?? this.repeatEnabled,
      enabled: enabled ?? this.enabled,
      soundSource: soundSource ?? this.soundSource,
      soundUri: soundUri ?? this.soundUri,
      vibrationPattern: vibrationPattern ?? this.vibrationPattern,
      gentleWakeEnabled: gentleWakeEnabled ?? this.gentleWakeEnabled,
      volumeStart: volumeStart ?? this.volumeStart,
      volumeMax: volumeMax ?? this.volumeMax,
      snoozeDurationMin: snoozeDurationMin ?? this.snoozeDurationMin,
      snoozeMax: snoozeMax ?? this.snoozeMax,
      wakeupCheckDelayMin: wakeupCheckDelayMin ?? this.wakeupCheckDelayMin,
      quickAlarm: quickAlarm ?? this.quickAlarm,
      quickTargetAt:
          clearQuickTargetAt ? null : (quickTargetAt ?? this.quickTargetAt),
      challenges: challenges ?? this.challenges,
      qrTargets: qrTargets ?? this.qrTargets,
      photoTargets: photoTargets ?? this.photoTargets,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
