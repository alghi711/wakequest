import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/models/alarm.dart';

class AlarmListSummaryStrip extends StatelessWidget {
  const AlarmListSummaryStrip({
    super.key,
    required this.alarms,
  });

  final List<Alarm> alarms;

  static int minuteDistance(Alarm a, Alarm b) {
    final minA = a.hour * 60 + a.minute;
    final minB = b.hour * 60 + b.minute;
    final raw = (minA - minB).abs();
    return raw > 720 ? 1440 - raw : raw;
  }

  static bool hasNearbyActiveAlarms(List<Alarm> alarms, {int thresholdMin = 10}) {
    final active = alarms.where((a) => a.enabled).toList(growable: false);
    for (var i = 0; i < active.length; i++) {
      for (var j = i + 1; j < active.length; j++) {
        if (minuteDistance(active[i], active[j]) <= thresholdMin) {
          return true;
        }
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (alarms.isEmpty) return const SizedBox.shrink();

    final total = alarms.length;
    final activeCount = alarms.where((a) => a.enabled).length;
    final withChallenges = alarms.where((a) => a.challenges.isNotEmpty).length;
    final repeatingCount =
        alarms.where((a) => a.repeatEnabled && a.daysOfWeek.isNotEmpty).length;
    final hasNearby = hasNearbyActiveAlarms(alarms);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          key: const Key('alarm-list-summary-strip'),
          children: [
            Expanded(
              child: _SummaryMetricTile(
                icon: Icons.alarm_on_rounded,
                label: 'Aktif',
                value: '$activeCount/$total',
                accent: WakeQuestColors.accentSoft,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SummaryMetricTile(
                icon: Icons.psychology_alt_rounded,
                label: 'Tantangan',
                value: '$withChallenges',
                accent: WakeQuestColors.infoBlue,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SummaryMetricTile(
                icon: Icons.repeat_rounded,
                label: 'Berulang',
                value: '$repeatingCount',
                accent: WakeQuestColors.successGreen,
              ),
            ),
          ],
        ),
        if (hasNearby) ...[
          const SizedBox(height: 8),
          Container(
            key: const Key('nearby-alarms-warning'),
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: WakeQuestColors.warningAmber.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: WakeQuestColors.warningAmber.withValues(alpha: 0.35),
              ),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 15,
                  color: WakeQuestColors.warningAmber,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Ada beberapa alarm aktif berdekatan (≤ 10 menit). WakeQuest tetap menanganinya berurutan.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: WakeQuestColors.textSecondaryDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _SummaryMetricTile extends StatelessWidget {
  const _SummaryMetricTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: WakeQuestColors.surfaceDark,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: WakeQuestColors.borderDark),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: accent),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: WakeQuestColors.textPrimaryDark,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: WakeQuestColors.textSecondaryDark,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
