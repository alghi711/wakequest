import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/quick_alarm_request.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/quick_alarm_validation_service.dart';

class QuickAlarmRepository {
  const QuickAlarmRepository({
    required this.alarmRepository,
    this.validator = const QuickAlarmValidationService(),
  });

  final SqliteAlarmRepository alarmRepository;
  final QuickAlarmValidationService validator;

  Future<QuickAlarmRecord> createQuickAlarm(
    QuickAlarmDraft draft, {
    DateTime? reference,
  }) async {
    final now = reference ?? DateTime.now();
    final validation = validator.validateDraft(draft, reference: now);
    if (!validation.isValid) {
      throw QuickAlarmValidationException(validation.errors);
    }

    final targetTime = validation.estimatedTriggerAt!;
    final saved = await alarmRepository.createAlarmAsync(draft.toAlarm(now));
    return QuickAlarmRecord(alarm: saved, targetTime: targetTime);
  }

  Future<List<Alarm>> fetchAllQuickAlarms() async {
    final all = await alarmRepository.fetchAllAlarms();
    return all.where((a) => a.quickAlarm).toList(growable: false);
  }

  Future<List<Alarm>> fetchActiveQuickAlarms() async {
    final db = await alarmRepository.database.open();
    final rows = await db.query(
      DbTables.alarms,
      columns: ['id'],
      where: 'quick_alarm = 1 AND enabled = 1',
      orderBy: 'hour ASC, minute ASC, id ASC',
    );
    final result = <Alarm>[];
    for (final row in rows) {
      final alarm = await alarmRepository.fetchAlarmById(row['id'] as int);
      if (alarm != null) {
        result.add(alarm);
      }
    }
    return List<Alarm>.unmodifiable(result);
  }

  Future<Alarm?> fetchQuickAlarmById(int alarmId) async {
    final alarm = await alarmRepository.fetchAlarmById(alarmId);
    if (alarm == null || !alarm.quickAlarm) return null;
    return alarm;
  }

  Future<bool> cancelQuickAlarm(int alarmId) async {
    final existing = await fetchQuickAlarmById(alarmId);
    if (existing == null) return false;
    return alarmRepository.deleteAlarmAsync(alarmId);
  }

  Future<void> restoreQuickAlarm(Alarm alarm) async {
    if (!alarm.quickAlarm) {
      throw ArgumentError.value(
        alarm.id,
        'alarm',
        'Hanya alarm dengan flag quickAlarm=true yang bisa dipulihkan di sini.',
      );
    }
    await alarmRepository.restoreAlarmAsync(alarm);
  }
}
