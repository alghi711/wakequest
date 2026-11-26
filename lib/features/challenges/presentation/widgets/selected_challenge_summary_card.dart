import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';

/// Displays the selected challenge count, visual quota bar, compact ordered
/// summary pills, and a one-tap clear-all action for Challenge Combination.
class SelectedChallengeSummaryCard extends StatelessWidget {
  const SelectedChallengeSummaryCard({
    super.key,
    required this.challenges,
    required this.maxSteps,
    required this.onRemoveAt,
    required this.onClearAll,
  });

  final List<AlarmChallengeConfig> challenges;
  final int maxSteps;
  final ValueChanged<int> onRemoveAt;
  final VoidCallback onClearAll;

  Color _accentFor(ChallengeType type) {
    return switch (type) {
      ChallengeType.math => WakeQuestColors.popYellow,
      ChallengeType.memory => WakeQuestColors.popPurple,
      ChallengeType.puzzle => WakeQuestColors.popSky,
      ChallengeType.typing => WakeQuestColors.popLime,
      ChallengeType.qr => WakeQuestColors.popGreen,
      ChallengeType.photo => WakeQuestColors.popPeach,
    };
  }

  @override
  Widget build(BuildContext context) {
    final count = challenges.length;
    final remaining = (maxSteps - count).clamp(0, maxSteps);

    return BrutalBox(
      key: const Key('selected-challenge-summary-card'),
      color: WakeQuestColors.card,
      radius: 15,
      shadowOffset: const Offset(3, 3),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Daftar Terpilih ($count/$maxSteps)',
                      key: const Key('selected-challenges-count-badge'),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: WakeQuestColors.ink,
                      ),
                    ),
                    Text(
                      count == 0
                          ? 'Belum ada tantangan · Alarm dimatikan langsung'
                          : (remaining == 0
                              ? 'Slot rangkaian penuh ($maxSteps tantangan)'
                              : 'Sisa $remaining slot tantangan lagi'),
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: WakeQuestColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (count > 0)
                TextButton.icon(
                  key: const Key('combo-clear-all-button'),
                  onPressed: onClearAll,
                  icon: const Icon(
                    Icons.delete_sweep_rounded,
                    size: 16,
                    color: WakeQuestColors.popPink,
                  ),
                  label: const Text(
                    'Kosongkan',
                    style: TextStyle(
                      fontSize: 12,
                      color: WakeQuestColors.ink,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),

          // Visual slot meter
          Row(
            key: const Key('selected-challenges-slot-bar'),
            children: [
              for (var i = 0; i < maxSteps; i++) ...[
                Expanded(
                  child: Container(
                    height: 8,
                    decoration: BoxDecoration(
                      color: i < count
                          ? _accentFor(challenges[i].type)
                          : WakeQuestColors.surfaceTint,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: WakeQuestColors.ink,
                        width: 1.4,
                      ),
                    ),
                  ),
                ),
                if (i < maxSteps - 1) const SizedBox(width: 5),
              ],
            ],
          ),
          if (count > 0) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var i = 0; i < count; i++)
                  Container(
                    key: Key('selected-summary-pill-$i'),
                    padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
                    decoration: BoxDecoration(
                      color: _accentFor(challenges[i].type)
                          .withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: WakeQuestColors.ink,
                        width: 1.5,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '#${i + 1} ${challenges[i].badgeLabel}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: WakeQuestColors.ink,
                          ),
                        ),
                        const SizedBox(width: 4),
                        InkWell(
                          key: Key('selected-summary-remove-$i'),
                          onTap: () => onRemoveAt(i),
                          child: const Icon(
                            Icons.close_rounded,
                            size: 14,
                            color: WakeQuestColors.ink,
                          ),
                        ),
                      ],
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
