import 'package:wakequest/core/models/alarm.dart';

class MediaValidationResult {
  const MediaValidationResult({
    required this.soundSource,
    required this.soundUri,
    required this.vibrationPattern,
    required this.usedFallbackSound,
    this.warnings = const <String>[],
  });

  final String soundSource;
  final String soundUri;
  final String vibrationPattern;
  final bool usedFallbackSound;
  final List<String> warnings;
}

typedef FileExistsChecker = Future<bool> Function(String path);

class AlarmMediaValidator {
  const AlarmMediaValidator({this.fileExistsChecker});

  static const String defaultBundledSound = 'sunrise_chime';
  static const String defaultVibrationPattern = 'STANDARD';

  static const Set<String> supportedAudioExtensions = {
    '.mp3',
    '.wav',
    '.ogg',
    '.m4a',
    '.aac',
    '.flac',
  };

  static const Map<String, List<int>> vibrationWaveforms = {
    'OFF': <int>[],
    'STANDARD': <int>[0, 500, 500],
    'HEARTBEAT': <int>[0, 200, 150, 200, 700],
    'STRONG': <int>[0, 800, 300],
  };

  final FileExistsChecker? fileExistsChecker;

  static bool isValidBundledSound(String? uri) =>
      uri != null && Alarm.bundledSoundLabels.containsKey(uri.trim());

  static bool isValidVibrationPattern(String pattern) =>
      vibrationWaveforms.containsKey(pattern.trim().toUpperCase());

  static List<int> waveformForPattern(String pattern) {
    final normalized = pattern.trim().toUpperCase();
    return List<int>.unmodifiable(
      vibrationWaveforms[normalized] ?? vibrationWaveforms[defaultVibrationPattern]!,
    );
  }

  static bool hasSupportedAudioExtension(String uri) {
    final lower = uri.trim().toLowerCase();
    if (lower.startsWith('content://')) return true;
    for (final ext in supportedAudioExtensions) {
      if (lower.endsWith(ext)) return true;
    }
    return false;
  }

  Future<MediaValidationResult> validateAndResolve({
    required String soundSource,
    required String? soundUri,
    required String vibrationPattern,
  }) async {
    final warnings = <String>[];
    final normalizedSource = soundSource.trim().toUpperCase();
    final trimmedUri = soundUri?.trim() ?? '';

    var resolvedSource = 'BUNDLED';
    var resolvedUri = defaultBundledSound;
    var usedFallbackSound = false;

    if (normalizedSource == 'FILE') {
      if (trimmedUri.isEmpty) {
        usedFallbackSound = true;
        warnings.add(
          'Path audio kustom kosong; beralih otomatis ke Sunrise Chime.',
        );
      } else if (!hasSupportedAudioExtension(trimmedUri)) {
        usedFallbackSound = true;
        warnings.add(
          'Format audio kustom tidak didukung; beralih otomatis ke Sunrise Chime.',
        );
      } else {
        final isContentUri = trimmedUri.toLowerCase().startsWith('content://');
        var fileAvailable = true;
        if (!isContentUri && fileExistsChecker != null) {
          fileAvailable = await fileExistsChecker!(trimmedUri);
        }

        if (fileAvailable) {
          resolvedSource = 'FILE';
          resolvedUri = trimmedUri;
        } else {
          usedFallbackSound = true;
          warnings.add(
            'File audio kustom tidak ditemukan atau telah dipindahkan; beralih otomatis ke Sunrise Chime.',
          );
        }
      }
    } else if (normalizedSource == 'BUNDLED') {
      if (isValidBundledSound(trimmedUri)) {
        resolvedSource = 'BUNDLED';
        resolvedUri = trimmedUri;
      } else {
        usedFallbackSound = true;
        warnings.add(
          'Suara bawaan tidak dikenali; menggunakan Sunrise Chime.',
        );
      }
    } else {
      usedFallbackSound = true;
      warnings.add(
        'Sumber suara tidak dikenali; menggunakan suara bawaan Sunrise Chime.',
      );
    }

    final normalizedVibration = vibrationPattern.trim().toUpperCase();
    var resolvedVibration = normalizedVibration;
    if (!isValidVibrationPattern(normalizedVibration)) {
      resolvedVibration = defaultVibrationPattern;
      warnings.add(
        'Pola getaran "$vibrationPattern" tidak valid; dikembalikan ke Getar Standar.',
      );
    }

    return MediaValidationResult(
      soundSource: resolvedSource,
      soundUri: resolvedUri,
      vibrationPattern: resolvedVibration,
      usedFallbackSound: usedFallbackSound,
      warnings: List<String>.unmodifiable(warnings),
    );
  }
}
