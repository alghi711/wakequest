import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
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
      backgroundColor: WakeQuestColors.canvas,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: WakeQuestColors.ink, width: 2.2),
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
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: WakeQuestColors.ink,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Pilih Audio Lokal (Simulasi)',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: WakeQuestColors.ink,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Jika file audio kustom nanti dipindahkan atau dihapus, WakeQuest otomatis beralih ke Sunrise Chime agar alarm tetap berbunyi.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: WakeQuestColors.inkMuted,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              for (final path in SoundAndVibrationSection.stubLocalAudioFiles) ...[
                BrutalBox(
                  key: Key('local-audio-${path.split('/').last}'),
                  color: WakeQuestColors.card,
                  radius: 13,
                  shadowOffset: const Offset(3, 3),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  onTap: () => Navigator.of(context).pop(path),
                  child: Row(
                    children: [
                      const BrutalIconSquare(
                        icon: Icons.audio_file_rounded,
                        color: WakeQuestColors.popYellow,
                        size: 36,
                        iconSize: 18,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              path.split('/').last,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: WakeQuestColors.ink,
                              ),
                            ),
                            Text(
                              path,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: WakeQuestColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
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
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _isPreviewPlaying
                ? WakeQuestColors.popLime.withValues(alpha: 0.35)
                : WakeQuestColors.canvas,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: WakeQuestColors.ink, width: 2),
          ),
          child: Row(
            children: [
              BrutalIconSquare(
                icon: _isPreviewPlaying
                    ? Icons.graphic_eq_rounded
                    : Icons.music_note_rounded,
                color: _isPreviewPlaying
                    ? WakeQuestColors.popGreen
                    : WakeQuestColors.popLime,
                size: 40,
                iconSize: 20,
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
                        fontWeight: FontWeight.w800,
                        color: WakeQuestColors.ink,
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
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: WakeQuestColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                key: const Key('sound-preview-button'),
                onPressed: _toggleSoundPreview,
                style: FilledButton.styleFrom(
                  backgroundColor: _isPreviewPlaying
                      ? WakeQuestColors.popPink
                      : WakeQuestColors.popYellow,
                  foregroundColor: WakeQuestColors.ink,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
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
              backgroundColor: isFileSource
                  ? WakeQuestColors.popPurple.withValues(alpha: 0.3)
                  : WakeQuestColors.surfaceTint,
              avatar: const Icon(
                Icons.folder_open_rounded,
                size: 16,
                color: WakeQuestColors.ink,
              ),
              label: Text(
                isFileSource ? 'Ganti Audio HP' : 'Audio dari HP',
              ),
              onPressed: _openLocalAudioPicker,
            ),
          ],
        ),
        const Divider(height: 28),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Pola Getaran',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: WakeQuestColors.ink,
                ),
              ),
            ),
            OutlinedButton.icon(
              key: const Key('vibration-preview-button'),
              onPressed:
                  widget.vibrationPattern == 'OFF' ? null : _testVibration,
              style: OutlinedButton.styleFrom(
                backgroundColor: _isTestingVibration
                    ? WakeQuestColors.popYellow
                    : WakeQuestColors.card,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: const Size(0, 34),
              ),
              icon: const Icon(Icons.vibration_rounded, size: 15),
              label: Text(
                _isTestingVibration ? 'Bergetar...' : 'Tes Getar',
                style: const TextStyle(fontSize: 12),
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
