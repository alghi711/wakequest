import 'package:flutter/foundation.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';

abstract class AlarmRepository extends ChangeNotifier {
  List<Alarm> get alarms;

  List<Alarm> get activeAlarms =>
      alarms.where((alarm) => alarm.enabled).toList(growable: false);

  Alarm? nextActiveAlarm([DateTime? reference]) {
    final now = reference ?? DateTime.now();
    Alarm? soonest;
    DateTime? soonestTime;

    for (final alarm in alarms) {
      if (!alarm.enabled) continue;
      final trigger = alarm.nextTriggerDateTime(now);
      if (trigger == null) continue;
      if (soonestTime == null || trigger.isBefore(soonestTime)) {
        soonestTime = trigger;
        soonest = alarm;
      }
    }
    return soonest;
  }

  Alarm? getById(int id);
  void toggleAlarm(int id, bool enabled);
  Alarm addAlarm(Alarm alarm);
  Alarm? duplicateAlarm(int id);
  void updateAlarm(Alarm alarm);
  void deleteAlarm(int id);
  void restoreAlarm(Alarm alarm);
}

class MockAlarmRepository extends AlarmRepository {
  MockAlarmRepository({List<Alarm>? initialAlarms})
      : _alarms = List<Alarm>.from(initialAlarms ?? _defaultSeedAlarms()) {
    _nextId = _alarms.isEmpty
        ? 1
        : _alarms.map((a) => a.id).reduce((a, b) => a > b ? a : b) + 1;
  }

  final List<Alarm> _alarms;
  late int _nextId;

  @override
  List<Alarm> get alarms {
    final sorted = List<Alarm>.from(_alarms)
      ..sort((a, b) {
        final timeA = a.hour * 60 + a.minute;
        final timeB = b.hour * 60 + b.minute;
        if (timeA != timeB) return timeA.compareTo(timeB);
        return a.id.compareTo(b.id);
      });
    return List.unmodifiable(sorted);
  }

  @override
  Alarm? getById(int id) {
    for (final alarm in _alarms) {
      if (alarm.id == id) return alarm;
    }
    return null;
  }

  @override
  void toggleAlarm(int id, bool enabled) {
    final index = _alarms.indexWhere((a) => a.id == id);
    if (index == -1) return;
    _alarms[index] = _alarms[index].copyWith(
      enabled: enabled,
      updatedAt: DateTime.now(),
    );
    notifyListeners();
  }

  @override
  Alarm addAlarm(Alarm alarm) {
    final now = DateTime.now();
    final created = alarm.copyWith(
      id: _nextId++,
      createdAt: now,
      updatedAt: now,
    );
    _alarms.add(created);
    notifyListeners();
    return created;
  }

  @override
  Alarm? duplicateAlarm(int id) {
    final source = getById(id);
    if (source == null) return null;
    final copyLabel = source.label.trim().isEmpty
        ? 'Salinan Alarm'
        : '${source.label.trim()} (Salinan)';
    return addAlarm(
      source.copyWith(
        label: copyLabel,
        quickAlarm: false,
        enabled: true,
      ),
    );
  }

  @override
  void updateAlarm(Alarm alarm) {
    final index = _alarms.indexWhere((a) => a.id == alarm.id);
    if (index == -1) return;
    _alarms[index] = alarm.copyWith(updatedAt: DateTime.now());
    notifyListeners();
  }

  @override
  void deleteAlarm(int id) {
    final before = _alarms.length;
    _alarms.removeWhere((a) => a.id == id);
    if (_alarms.length != before) {
      notifyListeners();
    }
  }

  @override
  void restoreAlarm(Alarm alarm) {
    if (_alarms.any((a) => a.id == alarm.id)) return;
    _alarms.add(alarm);
    if (alarm.id >= _nextId) {
      _nextId = alarm.id + 1;
    }
    notifyListeners();
  }

  static List<Alarm> _defaultSeedAlarms() {
    final now = DateTime.now();
    final quickTarget = now.add(const Duration(minutes: 30));

    return [
      Alarm(
        id: 1,
        label: 'Bangun Pagi & Olahraga',
        hour: 5,
        minute: 30,
        daysOfWeek: const [1, 2, 3, 4, 5],
        repeatEnabled: true,
        enabled: true,
        gentleWakeEnabled: true,
        snoozeDurationMin: 5,
        snoozeMax: 2,
        wakeupCheckDelayMin: 5,
        challenges: const [
          AlarmChallengeConfig(
            id: 101,
            type: ChallengeType.math,
            difficulty: ChallengeDifficulty.medium,
            sequenceOrder: 1,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      ),
      Alarm(
        id: 2,
        label: 'Siap Berangkat Kerja',
        hour: 6,
        minute: 15,
        daysOfWeek: const [1, 2, 3, 4, 5],
        repeatEnabled: true,
        enabled: true,
        gentleWakeEnabled: true,
        snoozeDurationMin: 5,
        snoozeMax: 3,
        wakeupCheckDelayMin: 10,
        challenges: const [
          AlarmChallengeConfig(
            id: 102,
            type: ChallengeType.math,
            difficulty: ChallengeDifficulty.easy,
            sequenceOrder: 1,
          ),
          AlarmChallengeConfig(
            id: 103,
            type: ChallengeType.typing,
            difficulty: ChallengeDifficulty.easy,
            sequenceOrder: 2,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      ),
      Alarm(
        id: 3,
        label: 'Istirahat Siang (30 mnt)',
        hour: quickTarget.hour,
        minute: quickTarget.minute,
        daysOfWeek: const [],
        repeatEnabled: false,
        enabled: true,
        quickAlarm: true,
        gentleWakeEnabled: false,
        snoozeDurationMin: 3,
        snoozeMax: 1,
        challenges: const [
          AlarmChallengeConfig(
            id: 104,
            type: ChallengeType.math,
            difficulty: ChallengeDifficulty.easy,
            sequenceOrder: 1,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      ),
      Alarm(
        id: 4,
        label: 'Bangun Akhir Pekan',
        hour: 7,
        minute: 30,
        daysOfWeek: const [6, 7],
        repeatEnabled: true,
        enabled: false,
        gentleWakeEnabled: true,
        snoozeDurationMin: 10,
        snoozeMax: 3,
        challenges: const [],
        createdAt: now,
        updatedAt: now,
      ),
    ];
  }
}
