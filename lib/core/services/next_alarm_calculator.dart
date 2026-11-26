import 'package:wakequest/core/models/alarm.dart';

class NextActiveAlarmResult {
  const NextActiveAlarmResult({
    required this.alarm,
    required this.triggerAt,
    required this.remaining,
  });

  final Alarm alarm;
  final DateTime triggerAt;
  final Duration remaining;
}

class NextAlarmCalculator {
  /// Computes the next strictly-future trigger timestamp for an enabled [alarm].
  /// Returns `null` if the alarm is disabled or has invalid repeat settings.
  static DateTime? computeNextTrigger(Alarm alarm, DateTime reference) {
    if (!alarm.enabled) return null;

    if (alarm.quickAlarm && alarm.quickTargetAt != null) {
      return alarm.quickTargetAt!.isAfter(reference)
          ? alarm.quickTargetAt
          : null;
    }

    final todaySlot = DateTime(
      reference.year,
      reference.month,
      reference.day,
      alarm.hour,
      alarm.minute,
    );

    if (!alarm.repeatEnabled || alarm.daysOfWeek.isEmpty) {
      if (todaySlot.isAfter(reference)) {
        return todaySlot;
      }
      return todaySlot.add(const Duration(days: 1));
    }

    final validDays = alarm.daysOfWeek.where((d) => d >= 1 && d <= 7).toSet();
    if (validDays.isEmpty) return null;

    for (var dayOffset = 0; dayOffset <= 7; dayOffset++) {
      final candidate = todaySlot.add(Duration(days: dayOffset));
      if (validDays.contains(candidate.weekday) &&
          candidate.isAfter(reference)) {
        return candidate;
      }
    }
    return null;
  }

  /// Finds the soonest upcoming active alarm from [alarms] relative to [reference].
  /// Breaks ties deterministically by lowest [Alarm.id].
  static NextActiveAlarmResult? findNextActive(
    Iterable<Alarm> alarms,
    DateTime reference,
  ) {
    NextActiveAlarmResult? best;

    for (final alarm in alarms) {
      if (!alarm.enabled) continue;
      final trigger = computeNextTrigger(alarm, reference);
      if (trigger == null) continue;

      final isBetter = best == null ||
          trigger.isBefore(best.triggerAt) ||
          (trigger.isAtSameMomentAs(best.triggerAt) &&
              alarm.id < best.alarm.id);

      if (isBetter) {
        best = NextActiveAlarmResult(
          alarm: alarm,
          triggerAt: trigger,
          remaining: trigger.difference(reference),
        );
      }
    }
    return best;
  }

  /// Returns all active alarms scheduled to fire at the exact same next minute
  /// as the soonest active alarm (for handling overlapping alarm edge cases).
  static List<NextActiveAlarmResult> findSimultaneousNext(
    Iterable<Alarm> alarms,
    DateTime reference,
  ) {
    final soonest = findNextActive(alarms, reference);
    if (soonest == null) return const [];

    final results = <NextActiveAlarmResult>[];
    for (final alarm in alarms) {
      if (!alarm.enabled) continue;
      final trigger = computeNextTrigger(alarm, reference);
      if (trigger != null && trigger.isAtSameMomentAs(soonest.triggerAt)) {
        results.add(
          NextActiveAlarmResult(
            alarm: alarm,
            triggerAt: trigger,
            remaining: trigger.difference(reference),
          ),
        );
      }
    }
    results.sort((a, b) => a.alarm.id.compareTo(b.alarm.id));
    return List.unmodifiable(results);
  }
}
