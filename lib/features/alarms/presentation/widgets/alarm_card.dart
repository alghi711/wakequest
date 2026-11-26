import 'package:flutter/services.dart';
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
    this.onDuplicate,
  });

  final Alarm alarm;
  final DateTime now;
  final ValueChanged<bool> onToggle;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final VoidCallback? onDuplicate;

  @override
  Widget build(BuildContext context) {
    final isEnabled = alarm.enabled;
    final primaryTextColor = isEnabled
        ? WakeQuestColors.textPrimaryDark
        : WakeQuestColors.textSecondaryDark.withValues(alpha: 0.7);
    final secondaryTextColor = isEnabled
        ? WakeQuestColors.textSecondaryDark
        : WakeQuestColors.textSecondaryDark.withValues(alpha: 0.5);

    final sortedChallenges = [...alarm.challenges]
      ..sort((a, b) => a.sequenceOrder.compareTo(b.sequenceOrder));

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
                            Flexible(
                              child: Text(
                                isEnabled
                                    ? alarm.countdownText(now)
                                    : 'Nonaktif',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  color: isEnabled
                                      ? WakeQuestColors.accentSoft
                                      : secondaryTextColor,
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
                      Semantics(
                        label: isEnabled
                            ? 'Nonaktifkan alarm ${alarm.displayLabel}'
                            : 'Aktifkan alarm ${alarm.displayLabel}',
                        toggled: isEnabled,
                        child: Switch(
                          key: Key('alarm-switch-${alarm.id}'),
                          value: isEnabled,
                          onChanged: (value) {
                            HapticFeedback.selectionClick();
                            onToggle(value);
                          },
                        ),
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
                          } else if (value == 'duplicate') {
                            onDuplicate?.call();
                          } else if (value == 'delete') {
                            onDelete();
                          }
                        },
                        itemBuilder: (context) => [
                          const PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(Icons.edit_rounded, size: 18),
                                SizedBox(width: 10),
                                Text('Ubah alarm'),
                              ],
                            ),
                          ),
                          if (onDuplicate != null)
                            const PopupMenuItem(
                              value: 'duplicate',
                              child: Row(
                                children: [
                                  Icon(Icons.copy_rounded, size: 18),
                                  SizedBox(width: 10),
                                  Text('Duplikat alarm'),
                                ],
                              ),
                            ),
                          const PopupMenuItem(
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
                  Expanded(
                    child: _WeekdayPillRow(
                      daysOfWeek: alarm.daysOfWeek,
                      repeatEnabled: alarm.repeatEnabled && !alarm.quickAlarm,
                      enabled: isEnabled,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      alarm.daysSummary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        fontSize: 12,
                        color: secondaryTextColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  _InlineMeta(
                    icon: Icons.music_note_rounded,
                    text: alarm.soundDisplayName,
                    color: secondaryTextColor,
                  ),
                  _InlineMeta(
                    icon: Icons.vibration_rounded,
                    text: alarm.vibrationDisplayName,
                    color: secondaryTextColor,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (sortedChallenges.isEmpty)
                    _FeatureBadge(
                      icon: Icons.touch_app_rounded,
                      label: 'Tanpa tantangan',
                      active: false,
                      enabled: isEnabled,
                    )
                  else
                    for (var i = 0; i < sortedChallenges.length; i++)
                      _FeatureBadge(
                        icon: sortedChallenges[i].type.icon,
                        label: sortedChallenges.length > 1
                            ? '${i + 1}. ${sortedChallenges[i].badgeLabel}'
                            : sortedChallenges[i].badgeLabel,
                        active: true,
                        enabled: isEnabled,
                      ),
                  if (alarm.gentleWakeEnabled)
                    _FeatureBadge(
                      icon: Icons.volume_up_rounded,
                      label: 'Gentle ${alarm.volumeStart}–${alarm.volumeMax}%',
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
                      label:
                          'Snooze ${alarm.snoozeDurationMin}m ×${alarm.snoozeMax}',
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

class _WeekdayPillRow extends StatelessWidget {
  const _WeekdayPillRow({
    required this.daysOfWeek,
    required this.repeatEnabled,
    required this.enabled,
  });

  final List<int> daysOfWeek;
  final bool repeatEnabled;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final activeSet = repeatEnabled ? daysOfWeek.toSet() : const <int>{};

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var day = 1; day <= 7; day++) ...[
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: activeSet.contains(day)
                  ? (enabled
                      ? WakeQuestColors.accent.withValues(alpha: 0.22)
                      : WakeQuestColors.surfaceElevatedDark)
                  : WakeQuestColors.bgDark.withValues(alpha: 0.45),
              border: Border.all(
                color: activeSet.contains(day)
                    ? (enabled
                        ? WakeQuestColors.accent.withValues(alpha: 0.65)
                        : WakeQuestColors.borderDark)
                    : WakeQuestColors.borderDark.withValues(alpha: 0.4),
              ),
            ),
            child: Text(
              Alarm.daySingleLetters[day] ?? '',
              style: TextStyle(
                fontSize: 10,
                fontWeight: activeSet.contains(day)
                    ? FontWeight.w700
                    : FontWeight.w500,
                color: activeSet.contains(day)
                    ? (enabled
                        ? WakeQuestColors.accentSoft
                        : WakeQuestColors.textSecondaryDark)
                    : WakeQuestColors.textSecondaryDark.withValues(alpha: 0.45),
              ),
            ),
          ),
          if (day < 7) const SizedBox(width: 4),
        ],
      ],
    );
  }
}

class _InlineMeta extends StatelessWidget {
  const _InlineMeta({
    required this.icon,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13.5, color: color),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            fontSize: 12,
            color: color,
          ),
        ),
      ],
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
