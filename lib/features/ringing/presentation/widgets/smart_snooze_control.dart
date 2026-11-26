import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/features/ringing/models/alarm_ring_session.dart';

/// Bounded Smart Snooze control displaying remaining snooze slots, next ring
/// time estimate, and an explicit exhausted-quota notice once `snoozeMax` is hit.
class SmartSnoozeControl extends StatelessWidget {
  const SmartSnoozeControl({
    super.key,
    required this.snoozeDurationMin,
    required this.snoozeUsed,
    required this.snoozeMax,
    required this.now,
    required this.onSnooze,
  });

  final int snoozeDurationMin;
  final int snoozeUsed;
  final int snoozeMax;
  final DateTime now;
  final VoidCallback onSnooze;

  int get _remaining => (snoozeMax - snoozeUsed).clamp(0, snoozeMax);
  bool get _canSnooze => snoozeMax > 0 && snoozeUsed < snoozeMax;

  @override
  Widget build(BuildContext context) {
    final nextRingTime = now.add(Duration(minutes: snoozeDurationMin));
    final nextClock = AlarmRingSession.formatClockHm(nextRingTime);

    return BrutalBox(
      key: const Key('smart-snooze-control'),
      color: WakeQuestColors.card,
      radius: 15,
      shadowOffset: const Offset(3, 3),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const BrutalIconSquare(
                icon: Icons.snooze_rounded,
                color: WakeQuestColors.popSky,
                size: 36,
                iconSize: 19,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Smart Snooze',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: WakeQuestColors.ink,
                      ),
                    ),
                    Text(
                      snoozeMax <= 0
                          ? 'Snooze dinonaktifkan untuk alarm ini'
                          : (_canSnooze
                              ? 'Berbunyi lagi pukul $nextClock (+$snoozeDurationMin mnt)'
                              : 'Kuota tunda telah habis'),
                      key: const Key('smart-snooze-subtitle'),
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
                key: const Key('smart-snooze-quota-tag'),
                label: snoozeMax <= 0
                    ? '0/0'
                    : 'Sisa $_remaining/$snoozeMax',
                color: _canSnooze
                    ? WakeQuestColors.popSky.withValues(alpha: 0.4)
                    : WakeQuestColors.surfaceTint,
              ),
            ],
          ),
          if (snoozeMax > 0) ...[
            const SizedBox(height: 10),
            Row(
              key: const Key('smart-snooze-slots'),
              children: [
                for (var i = 0; i < snoozeMax; i++) ...[
                  Expanded(
                    child: Container(
                      height: 10,
                      decoration: BoxDecoration(
                        color: i < _remaining
                            ? WakeQuestColors.popSky
                            : WakeQuestColors.surfaceTint,
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(
                          color: WakeQuestColors.ink,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                  if (i < snoozeMax - 1) const SizedBox(width: 6),
                ],
              ],
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              key: const Key('ring-snooze-button'),
              onPressed: _canSnooze ? onSnooze : null,
              icon: const Icon(Icons.snooze_rounded),
              label: Text(
                snoozeMax <= 0
                    ? 'Snooze Tidak Tersedia'
                    : (_canSnooze
                        ? 'Tunda $snoozeDurationMin menit (Sisa $_remaining/$snoozeMax)'
                        : 'Batas Snooze Tercapai ($snoozeUsed/$snoozeMax)'),
              ),
            ),
          ),
          if (!_canSnooze) ...[
            const SizedBox(height: 8),
            Container(
              key: const Key('ring-snooze-exhausted-banner'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: WakeQuestColors.popPeach.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: WakeQuestColors.ink, width: 1.6),
              ),
              child: Text(
                snoozeMax <= 0
                    ? 'Alarm ini diatur tanpa snooze. Selesaikan tantangan atau gunakan Hentikan Darurat.'
                    : 'Batas snooze tercapai ($snoozeMax kali). Selesaikan tantangan atau gunakan Hentikan Darurat.',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: WakeQuestColors.ink,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
