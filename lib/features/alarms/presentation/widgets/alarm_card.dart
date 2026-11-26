import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/models/alarm.dart';

class AlarmCard extends StatelessWidget {
  const AlarmCard({
    super.key,
    required this.alarm,
    required this.now,
    required this.onToggle,
    required this.onTap,
    required this.onDelete,
  });

  final Alarm alarm;
  final DateTime now;
  final ValueChanged<bool> onToggle;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final isEnabled = alarm.enabled;
    final primaryTextColor = isEnabled
        ? WakeQuestColors.textPrimaryDark
        : WakeQuestColors.textSecondaryDark.withValues(alpha: 0.7);
    final secondaryTextColor = isEnabled
        ? WakeQuestColors.textSecondaryDark
        : WakeQuestColors.textSecondaryDark.withValues(alpha: 0.5);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: isEnabled
                ? WakeQuestColors.surfaceDark
                : WakeQuestColors.surfaceDark.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isEnabled
                  ? WakeQuestColors.borderDark
                  : WakeQuestColors.borderDark.withValues(alpha: 0.5),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                alarm.displayLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: primaryTextColor,
                                ),
                              ),
                            ),
                            if (alarm.quickAlarm) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: WakeQuestColors.infoBlue
                                      .withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'Quick',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: WakeQuestColors.infoBlue,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              alarm.formattedTime,
                              style: TextStyle(
                                fontSize: 36,
                                fontWeight: FontWeight.w700,
                                height: 1.05,
                                letterSpacing: -1.0,
                                color: primaryTextColor,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            if (isEnabled)
                              Flexible(
                                child: Text(
                                  alarm.countdownText(now),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: WakeQuestColors.accentSoft,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Switch(
                        key: Key('alarm-switch-${alarm.id}'),
                        value: isEnabled,
                        onChanged: onToggle,
                      ),
                      PopupMenuButton<String>(
                        key: Key('alarm-menu-${alarm.id}'),
                        icon: Icon(
                          Icons.more_vert_rounded,
                          size: 20,
                          color: secondaryTextColor,
                        ),
                        color: WakeQuestColors.surfaceElevatedDark,
                        onSelected: (value) {
                          if (value == 'edit') {
                            onTap();
                          } else if (value == 'delete') {
                            onDelete();
                          }
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(Icons.edit_rounded, size: 18),
                                SizedBox(width: 10),
                                Text('Ubah alarm'),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                  color: WakeQuestColors.emergencyRed,
                                ),
                                SizedBox(width: 10),
                                Text(
                                  'Hapus alarm',
                                  style: TextStyle(
                                    color: WakeQuestColors.emergencyRed,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.repeat_rounded,
                    size: 14,
                    color: secondaryTextColor,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      alarm.daysSummary,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: secondaryTextColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (alarm.challenges.isEmpty)
                    _FeatureBadge(
                      icon: Icons.touch_app_rounded,
                      label: 'Tanpa tantangan',
                      active: false,
                      enabled: isEnabled,
                    )
                  else
                    for (final challenge in alarm.challenges)
                      _FeatureBadge(
                        icon: challenge.type.icon,
                        label: challenge.badgeLabel,
                        active: true,
                        enabled: isEnabled,
                      ),
                  if (alarm.gentleWakeEnabled)
                    _FeatureBadge(
                      icon: Icons.volume_up_rounded,
                      label: 'Gentle Wake',
                      active: false,
                      enabled: isEnabled,
                    ),
                  if (alarm.wakeupCheckDelayMin > 0)
                    _FeatureBadge(
                      icon: Icons.verified_user_outlined,
                      label: 'Cek ${alarm.wakeupCheckDelayMin}m',
                      active: false,
                      enabled: isEnabled,
                    ),
                  if (alarm.snoozeMax > 0)
                    _FeatureBadge(
                      icon: Icons.snooze_rounded,
                      label: 'Snooze ${alarm.snoozeDurationMin}m ×${alarm.snoozeMax}',
                      active: false,
                      enabled: isEnabled,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeatureBadge extends StatelessWidget {
  const _FeatureBadge({
    required this.icon,
    required this.label,
    required this.active,
    required this.enabled,
  });

  final IconData icon;
  final String label;
  final bool active;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final bgColor = active && enabled
        ? WakeQuestColors.accent.withValues(alpha: 0.14)
        : WakeQuestColors.surfaceElevatedDark.withValues(
            alpha: enabled ? 0.9 : 0.45,
          );
    final fgColor = active && enabled
        ? WakeQuestColors.accentSoft
        : WakeQuestColors.textSecondaryDark.withValues(
            alpha: enabled ? 1.0 : 0.6,
          );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: active && enabled
              ? WakeQuestColors.accent.withValues(alpha: 0.3)
              : WakeQuestColors.borderDark.withValues(alpha: 0.6),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fgColor),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: fgColor,
            ),
          ),
        ],
      ),
    );
  }
}
