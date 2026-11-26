import 'package:flutter_test/flutter_test.dart';
import 'package:wakequest/core/models/quick_alarm_request.dart';
import 'package:wakequest/core/services/quick_alarm_validation_service.dart';

void main() {
  const validator = QuickAlarmValidationService();

  group('QuickAlarmValidationService', () {
    test('rejects negative, zero, >23h59m durations and overly long labels',
        () {
      expect(
        validator.validateHoursAndMinutes(hours: 0, minutes: 0).isValid,
        isFalse,
      );
      expect(
        validator.validateHoursAndMinutes(hours: -1, minutes: 10).isValid,
        isFalse,
      );
      expect(
        validator.validateHoursAndMinutes(hours: 24, minutes: 0).isValid,
        isFalse,
      );
      expect(
        validator.validateHoursAndMinutes(hours: 1, minutes: 65).isValid,
        isFalse,
      );

      final tooLongLabel = 'A' * 61;
      final labelCheck = validator.validateDraft(
        QuickAlarmDraft(durationMinutes: 15, label: tooLongLabel),
      );
      expect(labelCheck.isValid, isFalse);
      expect(labelCheck.errors.first, contains('60'));
    });

    test('validates boundary durations, detects midnight rollover, and warns >=12h',
        () {
      final ref = DateTime(2026, 11, 26, 23, 50);

      final minValid = validator.validateHoursAndMinutes(
        hours: 0,
        minutes: 1,
        reference: ref,
      );
      expect(minValid.isValid, isTrue);
      expect(minValid.targetDayLabel, 'Hari ini');
      expect(minValid.estimatedTriggerAt, DateTime(2026, 11, 26, 23, 51));
      expect(minValid.warning, isNull);

      final rollover = validator.validateHoursAndMinutes(
        hours: 0,
        minutes: 25,
        reference: ref,
      );
      expect(rollover.isValid, isTrue);
      expect(rollover.targetDayLabel, 'Besok');
      expect(rollover.estimatedTriggerAt, DateTime(2026, 11, 27, 0, 15));

      final longDuration = validator.validateHoursAndMinutes(
        hours: 14,
        minutes: 0,
        reference: ref,
      );
      expect(longDuration.isValid, isTrue);
      expect(longDuration.warning, isNotNull);
    });
  });
}
