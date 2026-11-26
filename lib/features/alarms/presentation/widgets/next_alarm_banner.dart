import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/models/alarm.dart';

class NextAlarmBanner extends StatelessWidget {
  const NextAlarmBanner({
    super.key,
    required this.nextAlarm,
    required this.activeCount,
    required this.totalCount,
    required this.now,
    this.onTapAlarm,
  });

  final Alarm? nextAlarm;
  final int activeCount;
  final int totalCount;
  final DateTime now;
  final ValueChanged<Alarm>? onTapAlarm;

  String get _currentClock {
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final ss = now.second.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }

  @override
  Widget build(BuildContext context) {
    final alarm = nextAlarm;
    final countdown = alarm?.countdown(now);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const Key('next-alarm-card'),
        onTap: alarm != null && onTapAlarm != null
            ? () => onTapAlarm!(alarm)
            : null,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: alarm != null
                  ? const [
                      Color(0xFF23334F),
                      Color(0xFF151F32),
                    ]
                  : const [
                      Color(0xFF162033),
                      Color(0xFF111827),
                    ],
            ),
            border: Border.all(
              color: alarm != null
                  ? WakeQuestColors.accent.withValues(alpha: 0.4)
                  : WakeQuestColors.borderDark,
            ),
            boxShadow: alarm != null
                ? [
                    BoxShadow(
                      color: WakeQuestColors.accent.withValues(alpha: 0.08),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: alarm != null
                          ? WakeQuestColors.accent.withValues(alpha: 0.18)
                          : WakeQuestColors.surfaceElevatedDark,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          alarm != null
                              ? Icons.notifications_active_rounded
                              : Icons.notifications_off_rounded,
                          size: 14,
                          color: alarm != null
                              ? WakeQuestColors.accentSoft
                              : WakeQuestColors.textSecondaryDark,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          alarm != null
                              ? 'Alarm Berikutnya'
                              : 'Tidak Ada Alarm Aktif',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: alarm != null
                                ? WakeQuestColors.accentSoft
                                : WakeQuestColors.textSecondaryDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Text(
                    _currentClock,
                    key: const Key('live-clock-text'),
                    style: const TextStyle(
                      fontSize: 12,
                      color: WakeQuestColors.textSecondaryDark,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (alarm != null && countdown != null) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      alarm.formattedTime,
                      key: const Key('next-alarm-time'),
                      style: const TextStyle(
                        fontSize: 44,
                        fontWeight: FontWeight.w700,
                        height: 1.0,
                        letterSpacing: -1.5,
                        color: WakeQuestColors.textPrimaryDark,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${countdown.targetScheduleLabel(now)} · ${alarm.displayLabel}',
                            key: const Key('next-alarm-schedule-label'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: WakeQuestColors.textPrimaryDark,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            countdown.detailedText,
                            key: const Key('next-alarm-countdown-text'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: WakeQuestColors.accentSoft,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _CountdownSegments(countdown: countdown),
                if (alarm.challenges.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final challenge in alarm.challenges)
                        _NextChallengeChip(
                          icon: challenge.type.icon,
                          label: challenge.badgeLabel,
                        ),
                    ],
                  ),
                ],
              ] else ...[
                const Text(
                  'Semua alarm sedang nonaktif',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: WakeQuestColors.textPrimaryDark,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Aktifkan salah satu alarm di bawah atau buat alarm baru agar kamu bangun tepat waktu.',
                  style: TextStyle(
                    fontSize: 13,
                    color: WakeQuestColors.textSecondaryDark,
                    height: 1.4,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _SummaryPill(
                    icon: Icons.alarm_on_rounded,
                    label: '$activeCount aktif dari $totalCount alarm',
                  ),
                  const _SummaryPill(
                    icon: Icons.offline_bolt_rounded,
                    label: 'Offline · Lokal',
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

class _CountdownSegments extends StatelessWidget {
  const _CountdownSegments({required this.countdown});

  final AlarmCountdown countdown;

  @override
  Widget build(BuildContext context) {
    final segments = <(String, String)>[
      if (countdown.days > 0) (countdown.days.toString().padLeft(2, '0'), 'Hari'),
      (countdown.hours.toString().padLeft(2, '0'), 'Jam'),
      (countdown.minutes.toString().padLeft(2, '0'), 'Menit'),
      (countdown.seconds.toString().padLeft(2, '0'), 'Detik'),
    ];

    return Row(
      key: const Key('countdown-segments'),
      children: [
        for (var i = 0; i < segments.length; i++) ...[
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
              decoration: BoxDecoration(
                color: WakeQuestColors.bgDark.withValues(alpha: 0.52),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: WakeQuestColors.borderDark.withValues(alpha: 0.8),
                ),
              ),
              child: Column(
                children: [
                  Text(
                    segments[i].$1,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: WakeQuestColors.textPrimaryDark,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    segments[i].$2,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: WakeQuestColors.textSecondaryDark,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (i < segments.length - 1) const SizedBox(width: 8),
        ],
      ],
    );
  }
}

class _NextChallengeChip extends StatelessWidget {
  const _NextChallengeChip({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: WakeQuestColors.accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: WakeQuestColors.accent.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: WakeQuestColors.accentSoft),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: WakeQuestColors.accentSoft,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryPill extends StatelessWidget {
  const _SummaryPill({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: WakeQuestColors.bgDark.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: WakeQuestColors.borderDark.withValues(alpha: 0.7),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: WakeQuestColors.textSecondaryDark),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              color: WakeQuestColors.textSecondaryDark,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
