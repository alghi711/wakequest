import 'package:flutter_test/flutter_test.dart';
import 'package:wakequest/core/services/alarm_media_validator.dart';

void main() {
  group('AlarmMediaValidator', () {
    test('accepts valid bundled sounds and falls back on unknown bundled key',
        () async {
      const validator = AlarmMediaValidator();

      final valid = await validator.validateAndResolve(
        soundSource: 'BUNDLED',
        soundUri: 'classic_bell',
        vibrationPattern: 'HEARTBEAT',
      );
      expect(valid.soundSource, 'BUNDLED');
      expect(valid.soundUri, 'classic_bell');
      expect(valid.vibrationPattern, 'HEARTBEAT');
      expect(valid.usedFallbackSound, isFalse);
      expect(valid.warnings, isEmpty);

      final fallback = await validator.validateAndResolve(
        soundSource: 'BUNDLED',
        soundUri: 'non_existent_tone',
        vibrationPattern: 'UNKNOWN_MODE',
      );
      expect(fallback.soundUri, AlarmMediaValidator.defaultBundledSound);
      expect(fallback.vibrationPattern, 'STANDARD');
      expect(fallback.usedFallbackSound, isTrue);
      expect(fallback.warnings.length, 2);
    });

    test('validates local file extension, content:// URIs, and missing file fallback',
        () async {
      final existingFiles = {'/storage/emulated/0/Music/pagi.mp3'};
      final validator = AlarmMediaValidator(
        fileExistsChecker: (path) async => existingFiles.contains(path),
      );

      final validFile = await validator.validateAndResolve(
        soundSource: 'FILE',
        soundUri: '/storage/emulated/0/Music/pagi.mp3',
        vibrationPattern: 'STRONG',
      );
      expect(validFile.soundSource, 'FILE');
      expect(validFile.usedFallbackSound, isFalse);

      final validContentUri = await validator.validateAndResolve(
        soundSource: 'FILE',
        soundUri: 'content://media/external/audio/media/42',
        vibrationPattern: 'OFF',
      );
      expect(validContentUri.soundSource, 'FILE');
      expect(validContentUri.usedFallbackSound, isFalse);

      final deletedFile = await validator.validateAndResolve(
        soundSource: 'FILE',
        soundUri: '/storage/emulated/0/Music/deleted.mp3',
        vibrationPattern: 'STANDARD',
      );
      expect(deletedFile.soundSource, 'BUNDLED');
      expect(deletedFile.soundUri, 'sunrise_chime');
      expect(deletedFile.usedFallbackSound, isTrue);

      final badExtension = await validator.validateAndResolve(
        soundSource: 'FILE',
        soundUri: '/storage/emulated/0/Documents/notes.txt',
        vibrationPattern: 'STANDARD',
      );
      expect(badExtension.soundSource, 'BUNDLED');
      expect(badExtension.usedFallbackSound, isTrue);
    });

    test('returns expected waveform timings for each vibration pattern', () {
      expect(AlarmMediaValidator.waveformForPattern('OFF'), isEmpty);
      expect(AlarmMediaValidator.waveformForPattern('STANDARD'), [0, 500, 500]);
      expect(
        AlarmMediaValidator.waveformForPattern('HEARTBEAT'),
        [0, 200, 150, 200, 700],
      );
      expect(AlarmMediaValidator.waveformForPattern('STRONG'), [0, 800, 300]);
    });
  });
}
