import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/alarm_media_validator.dart';
import 'package:wakequest/core/services/alarm_scheduler_port.dart';
import 'package:wakequest/features/alarms/presentation/widgets/alarm_list_summary_strip.dart';

class AlarmValidationException implements Exception {
  const AlarmValidationException(this.errors);

  final List<String> errors;

  String get message => errors.join(' ');

  @override
  String toString() => 'AlarmValidationException: $message';
}

class SaveAlarmOutcome {
  const SaveAlarmOutcome({
    required this.alarm,
    required this.scheduleResult,
    this.warnings = const <String>[],
  });

  final Alarm alarm;
  final ScheduleResult scheduleResult;
  final List<String> warnings;
}

class ToggleAlarmOutcome {
  const ToggleAlarmOutcome({
    required this.alarm,
    required this.scheduleResult,
    required this.statusMessage,
  });

  final Alarm alarm;
  final ScheduleResult scheduleResult;
  final String statusMessage;
}

class DeleteAlarmOutcome {
  const DeleteAlarmOutcome({
    required this.deleted,
    this.deletedAlarm,
    this.nextActiveAlarm,
  });

  final bool deleted;
  final Alarm? deletedAlarm;
  final Alarm? nextActiveAlarm;
}

class AlarmService {
  const AlarmService({
    required this.repository,
    required this.scheduler,
    this.mediaValidator = const AlarmMediaValidator(),
  });

  static const int maxLabelLength = 60;

  final SqliteAlarmRepository repository;
  final AlarmSchedulerPort scheduler;
  final AlarmMediaValidator mediaValidator;

  List<String> validate(Alarm alarm) {
    final errors = <String>[];

    if (alarm.hour < 0 || alarm.hour > 23) {
      errors.add('Jam alarm harus berada di antara 0 dan 23.');
    }
    if (alarm.minute < 0 || alarm.minute > 59) {
      errors.add('Menit alarm harus berada di antara 0 dan 59.');
    }
    if (alarm.label.trim().length > maxLabelLength) {
      errors.add('Label alarm maksimal $maxLabelLength karakter.');
    }
    if (alarm.repeatEnabled && alarm.daysOfWeek.isEmpty) {
      errors.add('Pilih minimal 1 hari aktif saat pengulangan mingguan aktif.');
    }
    if (alarm.daysOfWeek.any((d) => d < 1 || d > 7)) {
      errors.add('Hari aktif tidak valid (harus 1 sampai 7).');
    }
    if (alarm.volumeStart < 0 ||
        alarm.volumeStart > 100 ||
        alarm.volumeMax < 0 ||
        alarm.volumeMax > 100) {
      errors.add('Volume alarm harus berada pada rentang 0% hingga 100%.');
    } else if (alarm.volumeStart > alarm.volumeMax) {
      errors.add('Volume awal Gentle Wake tidak boleh melebihi batas volume aman.');
    }
    if (alarm.snoozeDurationMin < 1) {
      errors.add('Durasi snooze minimal 1 menit.');
    }
    if (alarm.snoozeMax < 0) {
      errors.add('Jumlah maksimal snooze tidak boleh negatif.');
    }
    if (alarm.wakeupCheckDelayMin < 0) {
      errors.add('Jeda Wake-up Check tidak boleh negatif.');
    }
    return errors;
  }

  Alarm normalize(Alarm alarm) {
    final sortedDays = alarm.daysOfWeek.where((d) => d >= 1 && d <= 7).toSet().toList()
      ..sort();
    final normalizedChallenges = <AlarmChallengeConfig>[
      for (var i = 0; i < alarm.challenges.length; i++)
        alarm.challenges[i].copyWith(sequenceOrder: i + 1),
    ];

    final hasValidFileUri = alarm.soundSource == 'FILE' &&
        alarm.soundUri != null &&
        alarm.soundUri!.trim().isNotEmpty;

    final effectiveSoundSource =
        alarm.soundSource == 'FILE' && !hasValidFileUri
            ? 'BUNDLED'
            : alarm.soundSource;
    final effectiveSoundUri = effectiveSoundSource == 'BUNDLED'
        ? (alarm.soundUri?.trim().isNotEmpty == true
            ? alarm.soundUri!.trim()
            : 'sunrise_chime')
        : alarm.soundUri!.trim();

    return alarm.copyWith(
      label: alarm.label.trim(),
      daysOfWeek: sortedDays,
      repeatEnabled: alarm.repeatEnabled && sortedDays.isNotEmpty,
      soundSource: effectiveSoundSource,
      soundUri: effectiveSoundUri,
      challenges: normalizedChallenges,
    );
  }

  Future<SaveAlarmOutcome> saveAlarm(Alarm alarm) async {
    final errors = validate(alarm);
    if (errors.isNotEmpty) {
      throw AlarmValidationException(errors);
    }

    final media = await mediaValidator.validateAndResolve(
      soundSource: alarm.soundSource,
      soundUri: alarm.soundUri,
      vibrationPattern: alarm.vibrationPattern,
    );

    final warnings = <String>[...media.warnings];

    final normalized = normalize(
      alarm.copyWith(
        soundSource: media.soundSource,
        soundUri: media.soundUri,
        vibrationPattern: media.vibrationPattern,
      ),
    );
    final saved = await repository.saveAlarmAsync(normalized);

    final scheduleResult = saved.enabled
        ? await scheduler.scheduleAlarm(saved)
        : const ScheduleResult(
            scheduled: false,
            exact: false,
            fallbackReason: 'ALARM_DISABLED',
          );
    if (!saved.enabled) {
      await scheduler.cancelAlarm(saved.id);
    }

    if (saved.enabled && !scheduleResult.exact && scheduleResult.scheduled) {
      warnings.add(
        'Izin Exact Alarm tidak aktif; alarm memakai fallback perkiraan waktu sistem.',
      );
    }

    final allAlarms = await repository.fetchAllAlarms();
    final nearby = allAlarms.where(
      (other) =>
          other.id != saved.id &&
          other.enabled &&
          saved.enabled &&
          AlarmListSummaryStrip.minuteDistance(other, saved) <= 10,
    );
    if (nearby.isNotEmpty) {
      warnings.add(
        'Berdekatan dengan alarm "${nearby.first.displayLabel}" (${nearby.first.formattedTime}).',
      );
    }

    return SaveAlarmOutcome(
      alarm: saved,
      scheduleResult: scheduleResult,
      warnings: List<String>.unmodifiable(warnings),
    );
  }

  Future<Alarm?> loadAlarm(int id) => repository.fetchAlarmById(id);

  Future<List<Alarm>> loadAllAlarms() => repository.fetchAllAlarms();

  Future<Alarm?> toggleAlarm(int id, bool enabled) =>
      repository.toggleAlarmAsync(id, enabled);

  Future<ToggleAlarmOutcome?> toggleAlarmWithOutcome(
    int id,
    bool enabled, {
    DateTime? reference,
  }) async {
    final existing = await repository.fetchAlarmById(id);
    if (existing == null) return null;

    final updated = await repository.toggleAlarmAsync(id, enabled);
    if (updated == null) return null;

    if (enabled) {
      final schedule = await scheduler.scheduleAlarm(updated);
      final countdown = updated.countdownText(reference);
      final note = schedule.exact
          ? 'Alarm "${updated.displayLabel}" aktif · $countdown'
          : 'Alarm "${updated.displayLabel}" aktif (fallback sistem) · $countdown';
      return ToggleAlarmOutcome(
        alarm: updated,
        scheduleResult: schedule,
        statusMessage: note,
      );
    }

    await scheduler.cancelAlarm(id);
    return ToggleAlarmOutcome(
      alarm: updated,
      scheduleResult: const ScheduleResult(
        scheduled: false,
        exact: false,
        fallbackReason: 'ALARM_DISABLED',
      ),
      statusMessage: 'Alarm "${updated.displayLabel}" dinonaktifkan',
    );
  }

  Future<bool> deleteAlarm(int id) => repository.deleteAlarmAsync(id);

  Future<DeleteAlarmOutcome> deleteAlarmWithOutcome(
    int id, {
    DateTime? reference,
  }) async {
    final snapshot = await repository.fetchAlarmById(id);
    if (snapshot == null) {
      return const DeleteAlarmOutcome(deleted: false);
    }

    final deleted = await repository.deleteAlarmAsync(id);
    if (!deleted) {
      return const DeleteAlarmOutcome(deleted: false);
    }

    await scheduler.cancelAlarm(id);
    final nextActive = await repository.fetchNextActiveAlarm(reference);
    return DeleteAlarmOutcome(
      deleted: true,
      deletedAlarm: snapshot,
      nextActiveAlarm: nextActive,
    );
  }

  Future<SaveAlarmOutcome?> duplicateAlarm(int id) async {
    final existing = await repository.fetchAlarmById(id);
    if (existing == null) return null;

    final copyLabel = existing.label.trim().isEmpty
        ? 'Salinan Alarm'
        : '${existing.label.trim()} (Salinan)';
    final trimmed = copyLabel.length > maxLabelLength
        ? copyLabel.substring(0, maxLabelLength)
        : copyLabel;

    return saveAlarm(
      existing.copyWith(
        id: 0,
        label: trimmed,
        quickAlarm: false,
        enabled: true,
      ),
    );
  }

  Future<void> restoreAlarm(Alarm alarm) => repository.restoreAlarmAsync(alarm);
}
