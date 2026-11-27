enum RoutineLogStatus {
  pending('PENDING'),
  done('DONE'),
  skipped('SKIPPED');

  const RoutineLogStatus(this.code);
  final String code;

  static RoutineLogStatus fromCode(String? raw) {
    final norm = (raw ?? '').trim().toUpperCase();
    for (final v in RoutineLogStatus.values) {
      if (v.code == norm) return v;
    }
    return RoutineLogStatus.pending;
  }
}

class RoutineRecord {
  const RoutineRecord({
    this.id = 0,
    required this.name,
    this.isActive = true,
    required this.createdAt,
    this.updatedAt,
  });

  final int id;
  final String name;
  final bool isActive;
  final DateTime createdAt;
  final DateTime? updatedAt;

  factory RoutineRecord.fromDbMap(Map<String, Object?> row) {
    final created = DateTime.tryParse(row['created_at'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0);
    return RoutineRecord(
      id: row['id'] as int? ?? 0,
      name: row['name'] as String? ?? '',
      isActive: (row['is_active'] as int? ?? 1) == 1,
      createdAt: created,
      updatedAt: DateTime.tryParse(row['updated_at'] as String? ?? ''),
    );
  }
}

class RoutineItemRecord {
  const RoutineItemRecord({
    this.id = 0,
    required this.routineId,
    required this.title,
    required this.orderIndex,
    this.isEnabled = true,
    this.durationMin = 5,
    this.iconCode = 'sun',
    this.createdAt,
  });

  final int id;
  final int routineId;
  final String title;
  final int orderIndex;
  final bool isEnabled;
  final int durationMin;
  final String iconCode;
  final DateTime? createdAt;

  RoutineItemRecord copyWith({
    int? id,
    int? routineId,
    String? title,
    int? orderIndex,
    bool? isEnabled,
    int? durationMin,
    String? iconCode,
    DateTime? createdAt,
  }) {
    return RoutineItemRecord(
      id: id ?? this.id,
      routineId: routineId ?? this.routineId,
      title: title ?? this.title,
      orderIndex: orderIndex ?? this.orderIndex,
      isEnabled: isEnabled ?? this.isEnabled,
      durationMin: durationMin ?? this.durationMin,
      iconCode: iconCode ?? this.iconCode,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory RoutineItemRecord.fromDbMap(Map<String, Object?> row) {
    return RoutineItemRecord(
      id: row['id'] as int? ?? 0,
      routineId: row['routine_id'] as int,
      title: row['title'] as String? ?? '',
      orderIndex: row['order_index'] as int? ?? 0,
      isEnabled: (row['is_enabled'] as int? ?? 1) == 1,
      durationMin: row['duration_min'] as int? ?? 5,
      iconCode: row['icon_code'] as String? ?? 'sun',
      createdAt: DateTime.tryParse(row['created_at'] as String? ?? ''),
    );
  }
}

class RoutineDailyLogRecord {
  const RoutineDailyLogRecord({
    this.id = 0,
    required this.logDate,
    required this.routineItemId,
    this.alarmLogId,
    required this.status,
    this.completedAt,
    required this.updatedAt,
  });

  final int id;
  final String logDate; // YYYY-MM-DD local calendar key
  final int routineItemId;
  final int? alarmLogId;
  final RoutineLogStatus status;
  final DateTime? completedAt;
  final DateTime updatedAt;

  static String formatDateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  factory RoutineDailyLogRecord.fromDbMap(Map<String, Object?> row) {
    final updated = DateTime.tryParse(row['updated_at'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0);
    return RoutineDailyLogRecord(
      id: row['id'] as int? ?? 0,
      logDate: row['log_date'] as String? ?? '',
      routineItemId: row['routine_item_id'] as int,
      alarmLogId: row['alarm_log_id'] as int?,
      status: RoutineLogStatus.fromCode(row['status'] as String?),
      completedAt: DateTime.tryParse(row['completed_at'] as String? ?? ''),
      updatedAt: updated,
    );
  }
}
