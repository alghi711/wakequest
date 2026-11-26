import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';

/// Displays live Gentle Wake gradual volume ramp status and safe volume limit
/// on the full-screen alarm ringing page.
class GentleWakePanel extends StatelessWidget {
  const GentleWakePanel({
    super.key,
    required this.gentleWakeEnabled,
    required this.volumeStart,
    required this.volumeMax,
    required this.currentVolumePercent,
    required this.isRampPaused,
    this.onStepVolume,
    this.onToggleRampPause,
  });

  final bool gentleWakeEnabled;
  final int volumeStart;
  final int volumeMax;
  final int currentVolumePercent;
  final bool isRampPaused;
  final VoidCallback? onStepVolume;
  final VoidCallback? onToggleRampPause;

  bool get _reachedSafeLimit => currentVolumePercent >= volumeMax;

  double get _safeProgress {
    if (volumeMax <= 0) return 0;
    return (currentVolumePercent / volumeMax).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final statusLabel = !gentleWakeEnabled
        ? 'Volume Langsung'
        : (_reachedSafeLimit
            ? 'Batas Aman Tercapai'
            : (isRampPaused ? 'Ramp Dijeda' : 'Naik Bertahap'));

    final statusColor = !gentleWakeEnabled
        ? WakeQuestColors.surfaceTint
        : (_reachedSafeLimit
            ? WakeQuestColors.popLime
            : (isRampPaused
                ? WakeQuestColors.popGray
                : WakeQuestColors.popPeach));

    return BrutalBox(
      key: const Key('gentle-wake-panel'),
      color: WakeQuestColors.card,
      radius: 15,
      shadowOffset: const Offset(3, 3),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const BrutalIconSquare(
                icon: Icons.trending_up_rounded,
                color: WakeQuestColors.popPeach,
                size: 36,
                iconSize: 19,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Gentle Wake',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: WakeQuestColors.ink,
                      ),
                    ),
                    Text(
                      gentleWakeEnabled
                          ? 'Mulai $volumeStart% → Batas aman $volumeMax%'
                          : 'Nonaktif · Langsung di $volumeMax%',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: WakeQuestColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              BrutalTag(
                key: const Key('gentle-wake-status-tag'),
                label: statusLabel,
                color: statusColor,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Volume saat ini: $currentVolumePercent%',
                key: const Key('gentle-wake-current-volume'),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: WakeQuestColors.ink,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                'Maks aman: $volumeMax%',
                key: const Key('gentle-wake-max-volume'),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: WakeQuestColors.inkMuted,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          // Neo-Brutalist safe-capped volume meter bar
          Container(
            height: 16,
            width: double.infinity,
            decoration: BoxDecoration(
              color: WakeQuestColors.surfaceTint,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: WakeQuestColors.ink, width: 1.8),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: _safeProgress,
                child: Container(
                  key: const Key('gentle-wake-progress-fill'),
                  color: _reachedSafeLimit
                      ? WakeQuestColors.popGreen
                      : WakeQuestColors.popYellow,
                ),
              ),
            ),
          ),
          if (gentleWakeEnabled) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('gentle-wake-pause-ramp-button'),
                    onPressed: _reachedSafeLimit ? null : onToggleRampPause,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      minimumSize: const Size(0, 36),
                    ),
                    icon: Icon(
                      isRampPaused
                          ? Icons.play_arrow_rounded
                          : Icons.pause_rounded,
                      size: 16,
                    ),
                    label: Text(
                      isRampPaused ? 'Lanjutkan Ramp' : 'Jeda Ramp',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    key: const Key('gentle-wake-step-button'),
                    onPressed: _reachedSafeLimit ? null : onStepVolume,
                    style: FilledButton.styleFrom(
                      backgroundColor: WakeQuestColors.popLime,
                      foregroundColor: WakeQuestColors.ink,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      minimumSize: const Size(0, 36),
                    ),
                    icon: const Icon(Icons.volume_up_rounded, size: 16),
                    label: const Text(
                      '+10% Simulasi',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
