enum AlarmLogStatus {
  scheduled('SCHEDULED'),
  ringing('RINGING'),
  snoozed('SNOOZED'),
  dismissed('DISMISSED'),
  emergencyStopped('EMERGENCY_STOPPED'),
  wakeUpCheckFailed('WAKEUP_CHECK_FAILED'),
  expiredOffline('EXPIRED_OFFLINE');

  const AlarmLogStatus(this.code);
  final String code;

  static AlarmLogStatus fromCode(String? raw) {
    final normalized = (raw ?? '').trim().toUpperCase();
    for (final status in AlarmLogStatus.values) {
      if (status.code == normalized) return status;
    }
    return AlarmLogStatus.scheduled;
  }
}

/// Persistent history entry stored in SQLite `alarm_logs` for every alarm ring,
/// snooze, challenge dismissal, wake-up check, or emergency stop.
class AlarmLog {
  const AlarmLog({
    this.id = 0,
    this.alarmId,
    this.alarmLabelSnapshot = '',
    required this.scheduledAt,
    this.firedAt,
    this.dismissedAt,
    this.snoozeCount = 0,
    this.challengeCompleted = false,
    this.challengeAttempts = 0,
    this.wakeUpCheckPassed = false,
    this.wakeUpCheckScheduledAt,
    this.wakeUpCheckConfirmedAt,
    this.emergencyStopped = false,
    this.finalVolumePercent = 0,
    this.finalStatus = AlarmLogStatus.scheduled,
    required this.createdAt,
  });

  final int id;
  final int? alarmId;
  final String alarmLabelSnapshot;
  final DateTime scheduledAt;
  final DateTime? firedAt;
  final DateTime? dismissedAt;
  final int snoozeCount;
  final bool challengeCompleted;
  final int challengeAttempts;
  final bool wakeUpCheckPassed;
  final DateTime? wakeUpCheckScheduledAt;
  final DateTime? wakeUpCheckConfirmedAt;
  final bool emergencyStopped;
  final int finalVolumePercent;
  final AlarmLogStatus finalStatus;
  final DateTime createdAt;

  Map<String, Object?> toDbMap({bool includeId = false}) {
    final map = <String, Object?>{
      'alarm_id': alarmId,
      'alarm_label_snapshot': alarmLabelSnapshot,
      'scheduled_at': scheduledAt.toIso8601String(),
      'fired_at': firedAt?.toIso8601String(),
      'dismissed_at': dismissedAt?.toIso8601String(),
      'snooze_count': snoozeCount,
      'challenge_completed': challengeCompleted ? 1 : 0,
      'challenge_attempts': challengeAttempts,
      'wakeup_check_passed': wakeUpCheckPassed ? 1 : 0,
      'wakeup_check_scheduled_at': wakeUpCheckScheduledAt?.toIso8601String(),
      'wakeup_check_confirmed_at': wakeUpCheckConfirmedAt?.toIso8601String(),
      'emergency_stopped': emergencyStopped ? 1 : 0,
      'final_volume_percent': finalVolumePercent,
      'final_status': finalStatus.code,
      'created_at': createdAt.toIso8601String(),
    };
    if (includeId && id > 0) {
      map['id'] = id;
    }
    return map;
  }

  factory AlarmLog.fromDbMap(Map<String, Object?> row) {
    DateTime? parseOpt(Object? v) =>
        v is String && v.isNotEmpty ? DateTime.tryParse(v) : null;

    return AlarmLog(
      id: row['id'] as int? ?? 0,
      alarmId: row['alarm_id'] as int?,
      alarmLabelSnapshot: row['alarm_label_snapshot'] as String? ?? '',
      scheduledAt:
          parseOpt(row['scheduled_at']) ?? DateTime.fromMillisecondsSinceEpoch(0),
      firedAt: parseOpt(row['fired_at']),
      dismissedAt: parseOpt(row['dismissed_at']),
      snoozeCount: row['snooze_count'] as int? ?? 0,
      challengeCompleted: (row['challenge_completed'] as int? ?? 0) == 1,
      challengeAttempts: row['challenge_attempts'] as int? ?? 0,
      wakeUpCheckPassed: (row['wakeup_check_passed'] as int? ?? 0) == 1,
      wakeUpCheckScheduledAt: parseOpt(row['wakeup_check_scheduled_at']),
      wakeUpCheckConfirmedAt: parseOpt(row['wakeup_check_confirmed_at']),
      emergencyStopped: (row['emergency_stopped'] as int? ?? 0) == 1,
      finalVolumePercent: row['final_volume_percent'] as int? ?? 0,
      finalStatus: AlarmLogStatus.fromCode(row['final_status'] as String?),
      createdAt:
          parseOpt(row['created_at']) ?? DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  AlarmLog copyWith({
    int? id,
    int? alarmId,
    String? alarmLabelSnapshot,
    DateTime? scheduledAt,
    DateTime? firedAt,
    DateTime? dismissedAt,
    int? snoozeCount,
    bool? challengeCompleted,
    int? challengeAttempts,
    bool? wakeUpCheckPassed,
    DateTime? wakeUpCheckScheduledAt,
    DateTime? wakeUpCheckConfirmedAt,
    bool? emergencyStopped,
    int? finalVolumePercent,
    AlarmLogStatus? finalStatus,
    DateTime? createdAt,
  }) {
    return AlarmLog(
      id: id ?? this.id,
      alarmId: alarmId ?? this.alarmId,
      alarmLabelSnapshot: alarmLabelSnapshot ?? this.alarmLabelSnapshot,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      firedAt: firedAt ?? this.firedAt,
      dismissedAt: dismissedAt ?? this.dismissedAt,
      snoozeCount: snoozeCount ?? this.snoozeCount,
      challengeCompleted: challengeCompleted ?? this.challengeCompleted,
      challengeAttempts: challengeAttempts ?? this.challengeAttempts,
      wakeUpCheckPassed: wakeUpCheckPassed ?? this.wakeUpCheckPassed,
      wakeUpCheckScheduledAt:
          wakeUpCheckScheduledAt ?? this.wakeUpCheckScheduledAt,
      wakeUpCheckConfirmedAt:
          wakeUpCheckConfirmedAt ?? this.wakeUpCheckConfirmedAt,
      emergencyStopped: emergencyStopped ?? this.emergencyStopped,
      finalVolumePercent: finalVolumePercent ?? this.finalVolumePercent,
      finalStatus: finalStatus ?? this.finalStatus,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
