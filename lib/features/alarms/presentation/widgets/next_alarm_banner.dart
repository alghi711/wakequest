import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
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

    return BrutalFolderCard(
      key: const Key('next-alarm-card'),
      tabColor: alarm != null
          ? WakeQuestColors.popYellow
          : WakeQuestColors.popGray,
      tabLabel: alarm != null ? 'ALARM BERIKUTNYA' : 'NONAKTIF',
      bodyColor: WakeQuestColors.card,
      padding: const EdgeInsets.all(18),
      onTap: alarm != null && onTapAlarm != null
          ? () => onTapAlarm!(alarm)
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              BrutalIconSquare(
                icon: alarm != null
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_off_rounded,
                color: alarm != null
                    ? WakeQuestColors.popYellow
                    : WakeQuestColors.surfaceTint,
                size: 40,
                iconSize: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      alarm != null
                          ? 'Alarm Berikutnya'
                          : 'Tidak Ada Alarm Aktif',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: WakeQuestColors.ink,
                      ),
                    ),
                    Text(
                      '$activeCount aktif dari $totalCount alarm',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: WakeQuestColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              BrutalTag(
                key: const Key('live-clock-text'),
                label: _currentClock,
                color: WakeQuestColors.surfaceTint,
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
                    fontWeight: FontWeight.w900,
                    height: 0.98,
                    letterSpacing: -1.8,
                    color: WakeQuestColors.ink,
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
                          fontWeight: FontWeight.w800,
                          color: WakeQuestColors.ink,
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
                          fontWeight: FontWeight.w700,
                          color: WakeQuestColors.inkMuted,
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
                    BrutalTag(
                      icon: challenge.type.icon,
                      label: challenge.badgeLabel,
                      color: WakeQuestColors.popPurple.withValues(alpha: 0.22),
                    ),
                ],
              ),
            ],
          ] else ...[
            const Text(
              'Semua alarm sedang nonaktif',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                color: WakeQuestColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Aktifkan salah satu alarm di bawah atau buat alarm baru agar kamu bangun tepat waktu.',
              style: TextStyle(
                fontSize: 13,
                color: WakeQuestColors.inkMuted,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 12),
          const Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              BrutalTag(
                icon: Icons.offline_bolt_rounded,
                label: 'Offline · 100% Lokal',
                color: WakeQuestColors.popLime,
              ),
            ],
          ),
        ],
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
              padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
              decoration: BoxDecoration(
                color: WakeQuestColors.canvas,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: WakeQuestColors.ink, width: 1.8),
              ),
              child: Column(
                children: [
                  Text(
                    segments[i].$1,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: WakeQuestColors.ink,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    segments[i].$2,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: WakeQuestColors.inkMuted,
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
