import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/features/routine_stats/models/routine_stats_models.dart';

/// Detailed Neo-Brutalist summary card breaking down Snooze discipline and
/// Wake-up Challenge completion success across wake-up history entries.
class SnoozeChallengeSummaryCard extends StatelessWidget {
  const SnoozeChallengeSummaryCard({
    super.key,
    required this.entries,
  });

  final List<WakeUpHistoryEntry> entries;

  @override
  Widget build(BuildContext context) {
    final total = entries.length;
    final challengeWins = entries.where((e) => e.challengePassed).length;
    final zeroSnoozeDays =
        entries.where((e) => e.snoozeCount == 0 && !e.emergencyStopped).length;
    final emergencyStops = entries.where((e) => e.emergencyStopped).length;
    final totalSnoozes =
        entries.fold<int>(0, (sum, e) => sum + e.snoozeCount);
    final avgSnooze = total == 0 ? 0.0 : totalSnoozes / total;
    final successRate = total == 0 ? 0 : ((challengeWins * 100) / total).round();
    final zeroSnoozeRate =
        total == 0 ? 0 : ((zeroSnoozeDays * 100) / total).round();

    final String coachingTip;
    if (total == 0) {
      coachingTip =
          'Selesaikan alarm pertamamu untuk mulai memantau kedisiplinan snooze & tantangan.';
    } else if (avgSnooze <= 0.5 && successRate >= 80) {
      coachingTip =
          'Disiplin sangat baik! Kamu bangun tanpa sering menekan snooze.';
    } else if (avgSnooze > 1.2) {
      coachingTip =
          'Snooze cukup tinggi — pertimbangkan menurunkan batas maks snooze atau tambah Tantangan QR.';
    } else {
      coachingTip =
          'Progres konsisten! Kurangi 1 kali snooze besok pagi untuk menaikkan streak.';
    }

    return BrutalFolderCard(
      key: const ValueKey('snooze-challenge-summary-card'),
      tabColor: WakeQuestColors.popGreen,
      tabLabel: 'SNOOZE & KEBERHASILAN TANTANGAN',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _MetricTile(
                  icon: Icons.emoji_events_rounded,
                  iconColor: WakeQuestColors.popGreen,
                  label: 'Tantangan Tuntas',
                  primary: '$successRate%',
                  sublabel: '$challengeWins dari $total hari',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricTile(
                  icon: Icons.snooze_rounded,
                  iconColor: WakeQuestColors.popPink,
                  label: 'Rata-rata Snooze',
                  primary: '${avgSnooze.toStringAsFixed(1)}×',
                  sublabel: '$totalSnoozes× total ($zeroSnoozeDays hari 0×)',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Rasio Keberhasilan Tantangan',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: WakeQuestColors.ink,
                ),
              ),
              Text(
                '$successRate%',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  color: WakeQuestColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: total == 0 ? 0 : challengeWins / total,
            minHeight: 9,
            borderRadius: BorderRadius.circular(99),
            backgroundColor: WakeQuestColors.surfaceTint,
            color: WakeQuestColors.popGreen,
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Hari Tanpa Snooze',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: WakeQuestColors.ink,
                ),
              ),
              Text(
                '$zeroSnoozeRate%',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  color: WakeQuestColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: total == 0 ? 0 : zeroSnoozeDays / total,
            minHeight: 9,
            borderRadius: BorderRadius.circular(99),
            backgroundColor: WakeQuestColors.surfaceTint,
            color: WakeQuestColors.popYellow,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              BrutalTag(
                icon: Icons.bolt_rounded,
                label: 'Bebas Snooze: $zeroSnoozeDays hari',
                color: WakeQuestColors.popLime,
              ),
              if (emergencyStops > 0)
                BrutalTag(
                  icon: Icons.emergency_rounded,
                  label: 'Darurat: $emergencyStops×',
                  color: WakeQuestColors.popPink,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: WakeQuestColors.surfaceTint,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: WakeQuestColors.ink, width: 1.5),
            ),
            child: Text(
              coachingTip,
              key: const ValueKey('snooze-coaching-tip'),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: WakeQuestColors.ink,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.primary,
    required this.sublabel,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String primary;
  final String sublabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: WakeQuestColors.canvas,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: WakeQuestColors.ink, width: 1.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              BrutalIconSquare(
                icon: icon,
                color: iconColor,
                size: 30,
                iconSize: 16,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  primary,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: WakeQuestColors.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: WakeQuestColors.ink,
            ),
          ),
          Text(
            sublabel,
            style: const TextStyle(
              fontSize: 10.5,
              color: WakeQuestColors.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}
