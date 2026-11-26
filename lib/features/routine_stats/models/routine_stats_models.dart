import 'package:material_ui/material_ui.dart';

enum RoutineStatsTab {
  routine,
  stats,
}

enum StatsRangeFilter {
  sevenDays('7 Hari', 7),
  thirtyDays('30 Hari', 30);

  const StatsRangeFilter(this.label, this.days);
  final String label;
  final int days;
}

class RoutineChecklistItem {
  const RoutineChecklistItem({
    required this.id,
    required this.title,
    required this.orderIndex,
    this.durationMin = 5,
    this.isEnabled = true,
    this.isCompleted = false,
    this.isSkipped = false,
    this.icon = Icons.wb_sunny_rounded,
  });

  final int id;
  final String title;
  final int orderIndex;
  final int durationMin;
  final bool isEnabled;
  final bool isCompleted;
  final bool isSkipped;
  final IconData icon;

  RoutineChecklistItem copyWith({
    int? id,
    String? title,
    int? orderIndex,
    int? durationMin,
    bool? isEnabled,
    bool? isCompleted,
    bool? isSkipped,
    IconData? icon,
  }) {
    return RoutineChecklistItem(
      id: id ?? this.id,
      title: title ?? this.title,
      orderIndex: orderIndex ?? this.orderIndex,
      durationMin: durationMin ?? this.durationMin,
      isEnabled: isEnabled ?? this.isEnabled,
      isCompleted: isCompleted ?? this.isCompleted,
      isSkipped: isSkipped ?? this.isSkipped,
      icon: icon ?? this.icon,
    );
  }

  static List<RoutineChecklistItem> mockDefaults() => const [
        RoutineChecklistItem(
          id: 1,
          title: 'Minum 1 gelas air putih',
          orderIndex: 0,
          durationMin: 2,
          isCompleted: true,
          icon: Icons.water_drop_rounded,
        ),
        RoutineChecklistItem(
          id: 2,
          title: 'Rapikan tempat tidur',
          orderIndex: 1,
          durationMin: 3,
          isCompleted: true,
          icon: Icons.bed_rounded,
        ),
        RoutineChecklistItem(
          id: 3,
          title: 'Stretching ringan 5 menit',
          orderIndex: 2,
          durationMin: 5,
          isCompleted: false,
          icon: Icons.self_improvement_rounded,
        ),
        RoutineChecklistItem(
          id: 4,
          title: 'Cuci muka & sikat gigi',
          orderIndex: 3,
          durationMin: 5,
          isCompleted: false,
          icon: Icons.clean_hands_rounded,
        ),
        RoutineChecklistItem(
          id: 5,
          title: 'Tulis 3 prioritas hari ini',
          orderIndex: 4,
          durationMin: 4,
          isCompleted: false,
          icon: Icons.edit_note_rounded,
        ),
      ];
}

class WakeUpHistoryEntry {
  const WakeUpHistoryEntry({
    required this.id,
    required this.dayShort,
    required this.dateLabel,
    required this.wakeHour,
    required this.wakeMinute,
    required this.alarmLabel,
    required this.snoozeCount,
    required this.challengesCompleted,
    required this.challengesTotal,
    required this.routineCompletionPercent,
    this.wakeUpCheckPassed = true,
    this.emergencyStopped = false,
  });

  final int id;
  final String dayShort;
  final String dateLabel;
  final int wakeHour;
  final int wakeMinute;
  final String alarmLabel;
  final int snoozeCount;
  final int challengesCompleted;
  final int challengesTotal;
  final int routineCompletionPercent;
  final bool wakeUpCheckPassed;
  final bool emergencyStopped;

  String get formattedWakeTime =>
      '${wakeHour.toString().padLeft(2, '0')}:${wakeMinute.toString().padLeft(2, '0')}';

  bool get challengePassed =>
      !emergencyStopped &&
      (challengesTotal == 0 || challengesCompleted >= challengesTotal);

  static List<WakeUpHistoryEntry> mockSevenDays() => const [
        WakeUpHistoryEntry(
          id: 1,
          dayShort: 'Kam',
          dateLabel: 'Hari ini',
          wakeHour: 5,
          wakeMinute: 32,
          alarmLabel: 'Bangun Kerja',
          snoozeCount: 0,
          challengesCompleted: 2,
          challengesTotal: 2,
          routineCompletionPercent: 100,
        ),
        WakeUpHistoryEntry(
          id: 2,
          dayShort: 'Rab',
          dateLabel: 'Kemarin',
          wakeHour: 5,
          wakeMinute: 38,
          alarmLabel: 'Bangun Kerja',
          snoozeCount: 1,
          challengesCompleted: 2,
          challengesTotal: 2,
          routineCompletionPercent: 80,
        ),
        WakeUpHistoryEntry(
          id: 3,
          dayShort: 'Sel',
          dateLabel: '24 Nov',
          wakeHour: 5,
          wakeMinute: 30,
          alarmLabel: 'Bangun Kerja',
          snoozeCount: 0,
          challengesCompleted: 1,
          challengesTotal: 1,
          routineCompletionPercent: 100,
        ),
        WakeUpHistoryEntry(
          id: 4,
          dayShort: 'Sen',
          dateLabel: '23 Nov',
          wakeHour: 5,
          wakeMinute: 45,
          alarmLabel: 'Olahraga Pagi',
          snoozeCount: 2,
          challengesCompleted: 2,
          challengesTotal: 2,
          routineCompletionPercent: 60,
        ),
        WakeUpHistoryEntry(
          id: 5,
          dayShort: 'Min',
          dateLabel: '22 Nov',
          wakeHour: 6,
          wakeMinute: 20,
          alarmLabel: 'Santai Akhir Pekan',
          snoozeCount: 1,
          challengesCompleted: 1,
          challengesTotal: 1,
          routineCompletionPercent: 80,
        ),
        WakeUpHistoryEntry(
          id: 6,
          dayShort: 'Sab',
          dateLabel: '21 Nov',
          wakeHour: 6,
          wakeMinute: 12,
          alarmLabel: 'Lari Pagi',
          snoozeCount: 0,
          challengesCompleted: 1,
          challengesTotal: 1,
          routineCompletionPercent: 100,
        ),
        WakeUpHistoryEntry(
          id: 7,
          dayShort: 'Jum',
          dateLabel: '20 Nov',
          wakeHour: 5,
          wakeMinute: 50,
          alarmLabel: 'Bangun Kerja',
          snoozeCount: 1,
          challengesCompleted: 0,
          challengesTotal: 2,
          routineCompletionPercent: 40,
          emergencyStopped: true,
        ),
      ];
}

class AlarmStatsSummary {
  const AlarmStatsSummary({
    required this.averageWakeTimeLabel,
    required this.totalSnoozes,
    required this.challengeSuccessPercent,
    required this.routineAveragePercent,
    required this.currentStreakDays,
    required this.totalRecords,
  });

  final String averageWakeTimeLabel;
  final int totalSnoozes;
  final int challengeSuccessPercent;
  final int routineAveragePercent;
  final int currentStreakDays;
  final int totalRecords;

  factory AlarmStatsSummary.fromEntries(List<WakeUpHistoryEntry> entries) {
    if (entries.isEmpty) {
      return const AlarmStatsSummary(
        averageWakeTimeLabel: '--:--',
        totalSnoozes: 0,
        challengeSuccessPercent: 0,
        routineAveragePercent: 0,
        currentStreakDays: 0,
        totalRecords: 0,
      );
    }

    var totalMinutes = 0;
    var snoozes = 0;
    var challengeWins = 0;
    var routineSum = 0;
    var streak = 0;
    var streakBroken = false;

    for (final e in entries) {
      totalMinutes += (e.wakeHour * 60) + e.wakeMinute;
      snoozes += e.snoozeCount;
      if (e.challengePassed) {
        challengeWins++;
        if (!streakBroken) streak++;
      } else {
        streakBroken = true;
      }
      routineSum += e.routineCompletionPercent;
    }

    final avgMin = (totalMinutes / entries.length).round();
    final avgH = (avgMin ~/ 60).clamp(0, 23);
    final avgM = (avgMin % 60).clamp(0, 59);

    return AlarmStatsSummary(
      averageWakeTimeLabel:
          '${avgH.toString().padLeft(2, '0')}:${avgM.toString().padLeft(2, '0')}',
      totalSnoozes: snoozes,
      challengeSuccessPercent:
          ((challengeWins * 100) / entries.length).round(),
      routineAveragePercent: (routineSum / entries.length).round(),
      currentStreakDays: streak,
      totalRecords: entries.length,
    );
  }
}
