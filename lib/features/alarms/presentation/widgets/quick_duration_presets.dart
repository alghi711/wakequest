import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';

class QuickDurationPreset {
  const QuickDurationPreset({
    required this.minutes,
    required this.durationLabel,
    required this.scenarioLabel,
    required this.icon,
  });

  final int minutes;
  final String durationLabel;
  final String scenarioLabel;
  final IconData icon;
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
    ),
    QuickDurationPreset(
      minutes: 15,
      durationLabel: '15 menit',
      scenarioLabel: 'Istirahat Singkat',
      icon: Icons.coffee_rounded,
    ),
    QuickDurationPreset(
      minutes: 20,
      durationLabel: '20 menit',
      scenarioLabel: 'Power Nap',
      icon: Icons.bedtime_outlined,
    ),
    QuickDurationPreset(
      minutes: 30,
      durationLabel: '30 menit',
      scenarioLabel: 'Tidur Siang',
      icon: Icons.nights_stay_outlined,
    ),
    QuickDurationPreset(
      minutes: 45,
      durationLabel: '45 menit',
      scenarioLabel: 'Sesi Fokus',
      icon: Icons.self_improvement_rounded,
    ),
    QuickDurationPreset(
      minutes: 60,
      durationLabel: '1 jam',
      scenarioLabel: 'Istirahat Penuh',
      icon: Icons.hourglass_bottom_rounded,
    ),
    QuickDurationPreset(
      minutes: 90,
      durationLabel: '1 jam 30 menit',
      scenarioLabel: '1 Siklus Tidur',
      icon: Icons.hotel_rounded,
    ),
    QuickDurationPreset(
      minutes: 120,
      durationLabel: '2 jam',
      scenarioLabel: 'Tidur Panjang',
      icon: Icons.snooze_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 420 ? 4 : 2;
        const spacing = 8.0;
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
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
            decoration: BoxDecoration(
              color: selected
                  ? WakeQuestColors.infoBlue.withValues(alpha: 0.16)
                  : WakeQuestColors.bgDark.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected
                    ? WakeQuestColors.infoBlue
                    : WakeQuestColors.borderDark,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      preset.icon,
                      size: 16,
                      color: selected
                          ? WakeQuestColors.infoBlue
                          : WakeQuestColors.textSecondaryDark,
                    ),
                    const Spacer(),
                    if (selected)
                      const Icon(
                        Icons.check_circle_rounded,
                        size: 15,
                        color: WakeQuestColors.infoBlue,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  preset.durationLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: selected
                        ? WakeQuestColors.textPrimaryDark
                        : WakeQuestColors.textPrimaryDark.withValues(alpha: 0.9),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  preset.scenarioLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: selected
                        ? WakeQuestColors.infoBlue
                        : WakeQuestColors.textSecondaryDark,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
