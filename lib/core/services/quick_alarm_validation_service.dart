import 'package:wakequest/core/models/quick_alarm_request.dart';

class QuickAlarmValidationException implements Exception {
  const QuickAlarmValidationException(this.errors);

  final List<String> errors;

  String get message => errors.join(' ');

  @override
  String toString() => 'QuickAlarmValidationException: $message';
}

class QuickAlarmDurationValidationResult {
  const QuickAlarmDurationValidationResult({
    required this.isValid,
    required this.totalMinutes,
    this.estimatedTriggerAt,
    this.targetDayLabel,
    this.errors = const <String>[],
    this.warning,
  });

  final bool isValid;
  final int totalMinutes;
  final DateTime? estimatedTriggerAt;
  final String? targetDayLabel;
  final List<String> errors;
  final String? warning;
}

class QuickAlarmValidationService {
  const QuickAlarmValidationService();

  static const int minMinutes = QuickAlarmDraft.minDurationMinutes;
  static const int maxMinutes = QuickAlarmDraft.maxDurationMinutes;
  static const int maxLabelLength = 60;
  static const int longDurationWarningThresholdMin = 12 * 60;

  QuickAlarmDurationValidationResult validateHoursAndMinutes({
    required int hours,
    required int minutes,
    String label = '',
    DateTime? reference,
  }) {
    final errors = <String>[];
    if (hours < 0 || minutes < 0) {
      errors.add('Jam dan menit tidak boleh bernilai negatif.');
    }
    if (hours > 23) {
      errors.add('Durasi jam maksimal adalah 23 jam.');
    }
    if (minutes > 59) {
      errors.add('Durasi menit harus berada pada rentang 0 hingga 59.');
    }

    final totalMinutes = hours * 60 + minutes;
    if (errors.isEmpty) {
      return validateDraft(
        QuickAlarmDraft(durationMinutes: totalMinutes, label: label),
        reference: reference,
      );
    }

    if (label.trim().length > maxLabelLength) {
      errors.add('Label alarm cepat maksimal $maxLabelLength karakter.');
    }

    return QuickAlarmDurationValidationResult(
      isValid: false,
      totalMinutes: totalMinutes,
      errors: List<String>.unmodifiable(errors),
    );
  }

  QuickAlarmDurationValidationResult validateDraft(
    QuickAlarmDraft draft, {
    DateTime? reference,
  }) {
    final errors = <String>[];
    if (draft.durationMinutes < minMinutes) {
      errors.add('Durasi minimal 1 menit untuk menjadwalkan alarm cepat.');
    } else if (draft.durationMinutes > maxMinutes) {
      errors.add('Durasi maksimal Quick Alarm adalah 23 jam 59 menit.');
    }

    if (draft.label.trim().length > maxLabelLength) {
      errors.add('Label alarm cepat maksimal $maxLabelLength karakter.');
    }

    if (errors.isNotEmpty) {
      return QuickAlarmDurationValidationResult(
        isValid: false,
        totalMinutes: draft.durationMinutes,
        errors: List<String>.unmodifiable(errors),
      );
    }

    final now = reference ?? DateTime.now();
    final target = draft.computeTargetTime(now);
    final refDate = DateTime(now.year, now.month, now.day);
    final targetDate = DateTime(target.year, target.month, target.day);
    final dayDiff = targetDate.difference(refDate).inDays;
    final dayLabel = dayDiff == 0 ? 'Hari ini' : 'Besok';

    final warning = draft.durationMinutes >= longDurationWarningThresholdMin
        ? 'Durasi cukup panjang (≥ 12 jam) — pertimbangkan Smart Alarm jika ingin jadwal rutin.'
        : null;

    return QuickAlarmDurationValidationResult(
      isValid: true,
      totalMinutes: draft.durationMinutes,
      estimatedTriggerAt: target,
      targetDayLabel: dayLabel,
      warning: warning,
    );
  }
}
