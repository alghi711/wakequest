import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';

class QuickDurationPreset {
  const QuickDurationPreset({
    required this.minutes,
    required this.durationLabel,
    required this.scenarioLabel,
    required this.icon,
    required this.accentColor,
  });

  final int minutes;
  final String durationLabel;
  final String scenarioLabel;
  final IconData icon;
  final Color accentColor;
}

class QuickDurationPresetGrid extends StatelessWidget {
  const QuickDurationPresetGrid({
    super.key,
    required this.selectedMinutes,
    required this.onSelectPreset,
  });

  final int selectedMinutes;
  final ValueChanged<QuickDurationPreset> onSelectPreset;

  static const List<QuickDurationPreset> presets = [
    QuickDurationPreset(
      minutes: 5,
      durationLabel: '5 menit',
      scenarioLabel: 'Pengingat Cepat',
      icon: Icons.timer_outlined,
      accentColor: WakeQuestColors.popYellow,
    ),
    QuickDurationPreset(
      minutes: 15,
      durationLabel: '15 menit',
      scenarioLabel: 'Istirahat Singkat',
      icon: Icons.coffee_rounded,
      accentColor: WakeQuestColors.popLime,
    ),
    QuickDurationPreset(
      minutes: 20,
      durationLabel: '20 menit',
      scenarioLabel: 'Power Nap',
      icon: Icons.bedtime_outlined,
      accentColor: WakeQuestColors.popGreen,
    ),
    QuickDurationPreset(
      minutes: 30,
      durationLabel: '30 menit',
      scenarioLabel: 'Tidur Siang',
      icon: Icons.nights_stay_outlined,
      accentColor: WakeQuestColors.popPeach,
    ),
    QuickDurationPreset(
      minutes: 45,
      durationLabel: '45 menit',
      scenarioLabel: 'Sesi Fokus',
      icon: Icons.self_improvement_rounded,
      accentColor: WakeQuestColors.popPurple,
    ),
    QuickDurationPreset(
      minutes: 60,
      durationLabel: '1 jam',
      scenarioLabel: 'Istirahat Penuh',
      icon: Icons.hourglass_bottom_rounded,
      accentColor: WakeQuestColors.popPink,
    ),
    QuickDurationPreset(
      minutes: 90,
      durationLabel: '1 jam 30 menit',
      scenarioLabel: '1 Siklus Tidur',
      icon: Icons.hotel_rounded,
      accentColor: WakeQuestColors.popSky,
    ),
    QuickDurationPreset(
      minutes: 120,
      durationLabel: '2 jam',
      scenarioLabel: 'Tidur Panjang',
      icon: Icons.snooze_rounded,
      accentColor: WakeQuestColors.popYellow,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 420 ? 4 : 2;
        const spacing = 10.0;
        final itemWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return Wrap(
          key: const Key('quick-preset-grid'),
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final preset in presets)
              SizedBox(
                width: itemWidth,
                child: _PresetTile(
                  key: Key('quick-preset-${preset.minutes}'),
                  preset: preset,
                  selected: selectedMinutes == preset.minutes,
                  onTap: () => onSelectPreset(preset),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _PresetTile extends StatelessWidget {
  const _PresetTile({
    super.key,
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  final QuickDurationPreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '${preset.durationLabel}, ${preset.scenarioLabel}',
      child: BrutalBox(
        color: selected ? WakeQuestColors.popYellow : WakeQuestColors.card,
        radius: 13,
        shadowOffset: selected ? const Offset(4, 4) : const Offset(2.5, 2.5),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                BrutalIconSquare(
                  icon: preset.icon,
                  color: selected ? WakeQuestColors.card : preset.accentColor,
                  size: 30,
                  iconSize: 16,
                ),
                const Spacer(),
                if (selected)
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 16,
                    color: WakeQuestColors.ink,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              preset.durationLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                color: WakeQuestColors.ink,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 1),
            Text(
              preset.scenarioLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: selected
                    ? WakeQuestColors.ink
                    : WakeQuestColors.inkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
