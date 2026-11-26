import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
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

  Color get _folderAccent {
    if (!alarm.enabled) return WakeQuestColors.popGray;
    if (alarm.quickAlarm) return WakeQuestColors.popGreen;
    if (alarm.challenges.length >= 2) return WakeQuestColors.popPurple;
    if (alarm.challenges.isNotEmpty) return WakeQuestColors.popPeach;
    return WakeQuestColors.popLime;
  }

  IconData get _folderIcon {
    if (alarm.quickAlarm) return Icons.bolt_rounded;
    if (alarm.challenges.isNotEmpty) return alarm.challenges.first.type.icon;
    return Icons.alarm_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final isEnabled = alarm.enabled;
    final primaryTextColor =
        isEnabled ? WakeQuestColors.ink : WakeQuestColors.inkMuted;
    final secondaryTextColor = isEnabled
        ? WakeQuestColors.inkMuted
        : WakeQuestColors.inkMuted.withValues(alpha: 0.72);

    final sortedChallenges = [...alarm.challenges]
      ..sort((a, b) => a.sequenceOrder.compareTo(b.sequenceOrder));

    return BrutalFolderCard(
      tabColor: _folderAccent,
      tabLabel: alarm.quickAlarm
          ? 'QUICK'
          : (isEnabled ? 'AKTIF' : 'NONAKTIF'),
      tabWidth: 84,
      bodyColor: isEnabled ? WakeQuestColors.card : WakeQuestColors.surfaceTint,
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BrutalIconSquare(
                icon: _folderIcon,
                color: _folderAccent,
                size: 44,
                iconSize: 22,
              ),
              const SizedBox(width: 12),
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
                              fontWeight: FontWeight.w800,
                              color: primaryTextColor,
                            ),
                          ),
                        ),
                        if (alarm.quickAlarm) ...[
                          const SizedBox(width: 6),
                          const BrutalTag(
                            label: 'Quick',
                            color: WakeQuestColors.popPink,
                            textColor: Colors.white,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          alarm.formattedTime,
                          style: TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w900,
                            height: 1.0,
                            letterSpacing: -1.4,
                            color: primaryTextColor,
                            fontFeatures: const [
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            isEnabled ? alarm.countdownText(now) : 'Nonaktif',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: secondaryTextColor,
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
                    icon: const Icon(
                      Icons.more_vert_rounded,
                      size: 20,
                      color: WakeQuestColors.ink,
                    ),
                    color: WakeQuestColors.card,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(
                        color: WakeQuestColors.ink,
                        width: 2,
                      ),
                    ),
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
                            Text(
                              'Ubah alarm',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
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
                              Text(
                                'Duplikat alarm',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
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
                              color: WakeQuestColors.popPink,
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Hapus alarm',
                              style: TextStyle(
                                color: WakeQuestColors.popPink,
                                fontWeight: FontWeight.w800,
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
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  alarm.daysSummary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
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
                const BrutalTag(
                  icon: Icons.touch_app_rounded,
                  label: 'Tanpa tantangan',
                  color: WakeQuestColors.surfaceTint,
                )
              else
                for (var i = 0; i < sortedChallenges.length; i++)
                  BrutalTag(
                    icon: sortedChallenges[i].type.icon,
                    label: sortedChallenges.length > 1
                        ? '${i + 1}. ${sortedChallenges[i].badgeLabel}'
                        : sortedChallenges[i].badgeLabel,
                    color: isEnabled
                        ? WakeQuestColors.popYellow.withValues(alpha: 0.65)
                        : WakeQuestColors.surfaceTint,
                  ),
              if (alarm.gentleWakeEnabled)
                BrutalTag(
                  icon: Icons.volume_up_rounded,
                  label: 'Gentle ${alarm.volumeStart}–${alarm.volumeMax}%',
                  color: isEnabled
                      ? WakeQuestColors.popLime.withValues(alpha: 0.55)
                      : WakeQuestColors.surfaceTint,
                ),
              if (alarm.wakeupCheckDelayMin > 0)
                BrutalTag(
                  icon: Icons.verified_user_outlined,
                  label: 'Cek ${alarm.wakeupCheckDelayMin}m',
                  color: WakeQuestColors.surfaceTint,
                ),
              if (alarm.snoozeMax > 0)
                BrutalTag(
                  icon: Icons.snooze_rounded,
                  label:
                      'Snooze ${alarm.snoozeDurationMin}m ×${alarm.snoozeMax}',
                  color: WakeQuestColors.surfaceTint,
                ),
            ],
          ),
        ],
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
              borderRadius: BorderRadius.circular(6),
              color: activeSet.contains(day)
                  ? (enabled
                      ? WakeQuestColors.popYellow
                      : WakeQuestColors.popGray.withValues(alpha: 0.4))
                  : WakeQuestColors.canvas,
              border: Border.all(
                color: activeSet.contains(day)
                    ? WakeQuestColors.ink
                    : WakeQuestColors.ink.withValues(alpha: 0.25),
                width: activeSet.contains(day) ? 1.6 : 1,
              ),
            ),
            child: Text(
              Alarm.daySingleLetters[day] ?? '',
              style: TextStyle(
                fontSize: 10,
                fontWeight: activeSet.contains(day)
                    ? FontWeight.w900
                    : FontWeight.w600,
                color: activeSet.contains(day)
                    ? WakeQuestColors.ink
                    : WakeQuestColors.inkMuted.withValues(alpha: 0.65),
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
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}
