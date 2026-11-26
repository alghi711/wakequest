import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/models/alarm.dart';

class BundledSoundOption {
  const BundledSoundOption({
    required this.uri,
    required this.title,
    required this.subtitle,
  });

  final String uri;
  final String title;
  final String subtitle;
}

class VibrationPatternOption {
  const VibrationPatternOption({
    required this.code,
    required this.title,
    required this.rhythmHint,
  });

  final String code;
  final String title;
  final String rhythmHint;
}

class SoundAndVibrationSection extends StatefulWidget {
  const SoundAndVibrationSection({
    super.key,
    required this.soundSource,
    required this.soundUri,
    required this.vibrationPattern,
    required this.onSoundChanged,
    required this.onVibrationChanged,
  });

  final String soundSource;
  final String? soundUri;
  final String vibrationPattern;
  final void Function(String source, String uri) onSoundChanged;
  final ValueChanged<String> onVibrationChanged;

  static const List<BundledSoundOption> bundledSounds = [
    BundledSoundOption(
      uri: 'sunrise_chime',
      title: 'Sunrise Chime',
      subtitle: 'Lembut & bertahap untuk bangun tenang',
    ),
    BundledSoundOption(
      uri: 'morning_breeze',
      title: 'Morning Breeze',
      subtitle: 'Suasana pagi segar dengan nada akustik',
    ),
    BundledSoundOption(
      uri: 'classic_bell',
      title: 'Classic Bell',
      subtitle: 'Dering lonceng klasik yang jelas',
    ),
    BundledSoundOption(
      uri: 'energetic_pulse',
      title: 'Energetic Pulse',
      subtitle: 'Ritme tegas untuk tidur nyenyak',
    ),
  ];

  static const List<String> stubLocalAudioFiles = [
    '/storage/emulated/0/Music/semangat_pagi.mp3',
    '/storage/emulated/0/Ringtones/kicau_burung.ogg',
    '/storage/emulated/0/Download/piano_pagi.wav',
  ];

  static const List<VibrationPatternOption> vibrationOptions = [
    VibrationPatternOption(
      code: 'OFF',
      title: 'Tanpa Getar',
      rhythmHint: 'Hanya suara',
    ),
    VibrationPatternOption(
      code: 'STANDARD',
      title: 'Standar',
      rhythmHint: '500ms · 500ms',
    ),
    VibrationPatternOption(
      code: 'HEARTBEAT',
      title: 'Pola Detak',
      rhythmHint: '200ms · 150ms · 200ms',
    ),
    VibrationPatternOption(
      code: 'STRONG',
      title: 'Getar Kuat',
      rhythmHint: '800ms · 300ms',
    ),
  ];

  @override
  State<SoundAndVibrationSection> createState() =>
      _SoundAndVibrationSectionState();
}

class _SoundAndVibrationSectionState extends State<SoundAndVibrationSection> {
  bool _isPreviewPlaying = false;
  bool _isTestingVibration = false;
  Timer? _previewTimer;
  Timer? _vibrationTimer;

  @override
  void dispose() {
    _previewTimer?.cancel();
    _vibrationTimer?.cancel();
    super.dispose();
  }

  void _toggleSoundPreview() {
    _previewTimer?.cancel();
    if (_isPreviewPlaying) {
      setState(() => _isPreviewPlaying = false);
      return;
    }

    HapticFeedback.lightImpact();
    setState(() => _isPreviewPlaying = true);
    _previewTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) {
        setState(() => _isPreviewPlaying = false);
      }
    });
  }

  void _testVibration() {
    if (widget.vibrationPattern == 'OFF') return;
    _vibrationTimer?.cancel();
    HapticFeedback.heavyImpact();
    setState(() => _isTestingVibration = true);
    _vibrationTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) {
        setState(() => _isTestingVibration = false);
      }
    });
  }

  Future<void> _openLocalAudioPicker() async {
    final pickedPath = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: WakeQuestColors.surfaceDark,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: WakeQuestColors.borderDark,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Pilih Audio Lokal (Simulasi)',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: WakeQuestColors.textPrimaryDark,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Jika file audio kustom nanti dipindahkan atau dihapus, WakeQuest otomatis beralih ke Sunrise Chime agar alarm tetap berbunyi.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: WakeQuestColors.textSecondaryDark,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              for (final path in SoundAndVibrationSection.stubLocalAudioFiles)
                ListTile(
                  key: Key('local-audio-${path.split('/').last}'),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                  leading: const Icon(
                    Icons.audio_file_rounded,
                    color: WakeQuestColors.accentSoft,
                  ),
                  title: Text(path.split('/').last),
                  subtitle: Text(
                    path,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  onTap: () => Navigator.of(context).pop(path),
                ),
            ],
          ),
        ),
      ),
    );

    if (pickedPath != null && mounted) {
      widget.onSoundChanged('FILE', pickedPath);
    }
  }

  String get _currentSoundTitle {
    if (widget.soundSource == 'FILE' &&
        widget.soundUri != null &&
        widget.soundUri!.isNotEmpty) {
      return widget.soundUri!.split('/').last;
    }
    return Alarm.bundledSoundLabels[widget.soundUri] ?? 'Sunrise Chime';
  }

  @override
  Widget build(BuildContext context) {
    final isFileSource = widget.soundSource == 'FILE';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Active Sound + Preview bar
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: WakeQuestColors.bgDark.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _isPreviewPlaying
                  ? WakeQuestColors.accent
                  : WakeQuestColors.borderDark,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: WakeQuestColors.accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  _isPreviewPlaying
                      ? Icons.graphic_eq_rounded
                      : Icons.music_note_rounded,
                  color: WakeQuestColors.accentSoft,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _currentSoundTitle,
                      key: const Key('selected-sound-title'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: WakeQuestColors.textPrimaryDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _isPreviewPlaying
                          ? 'Memutar pratinjau suara...'
                          : (isFileSource
                              ? 'Audio dari penyimpanan HP'
                              : 'Suara bawaan WakeQuest'),
                      key: const Key('sound-preview-status'),
                      style: TextStyle(
                        fontSize: 12,
                        color: _isPreviewPlaying
                            ? WakeQuestColors.accentSoft
                            : WakeQuestColors.textSecondaryDark,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonalIcon(
                key: const Key('sound-preview-button'),
                onPressed: _toggleSoundPreview,
                icon: Icon(
                  _isPreviewPlaying
                      ? Icons.stop_rounded
                      : Icons.play_arrow_rounded,
                  size: 18,
                ),
                label: Text(_isPreviewPlaying ? 'Stop' : 'Pratinjau'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Bundled sound choices
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final option in SoundAndVibrationSection.bundledSounds)
              ChoiceChip(
                key: Key('sound-bundled-${option.uri}'),
                label: Text(option.title),
                selected: !isFileSource && widget.soundUri == option.uri,
                onSelected: (_) {
                  if (_isPreviewPlaying) _toggleSoundPreview();
                  widget.onSoundChanged('BUNDLED', option.uri);
                },
              ),
            ActionChip(
              key: const Key('sound-pick-file-button'),
              avatar: const Icon(
                Icons.folder_open_rounded,
                size: 16,
                color: WakeQuestColors.accentSoft,
              ),
              label: Text(
                isFileSource ? 'Ganti Audio HP' : 'Audio dari HP',
              ),
              onPressed: _openLocalAudioPicker,
            ),
          ],
        ),
        const Divider(height: 28),
        // Vibration section
        Row(
          children: [
            const Expanded(
              child: Text(
                'Pola Getaran',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: WakeQuestColors.textPrimaryDark,
                ),
              ),
            ),
            TextButton.icon(
              key: const Key('vibration-preview-button'),
              onPressed:
                  widget.vibrationPattern == 'OFF' ? null : _testVibration,
              icon: Icon(
                Icons.vibration_rounded,
                size: 16,
                color: _isTestingVibration
                    ? WakeQuestColors.accentSoft
                    : null,
              ),
              label: Text(
                _isTestingVibration ? 'Bergetar...' : 'Tes Getar',
                style: const TextStyle(fontSize: 12.5),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final pattern in SoundAndVibrationSection.vibrationOptions)
              ChoiceChip(
                key: Key('vibration-option-${pattern.code}'),
                label: Text(pattern.title),
                selected: widget.vibrationPattern == pattern.code,
                onSelected: (_) => widget.onVibrationChanged(pattern.code),
              ),
          ],
        ),
      ],
    );
  }
}
