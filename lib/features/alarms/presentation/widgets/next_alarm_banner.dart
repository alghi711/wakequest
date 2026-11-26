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
  });

  final Alarm? nextAlarm;
  final int activeCount;
  final int totalCount;
  final DateTime now;

  String get _currentClock {
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final alarm = nextAlarm;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: alarm != null
              ? const [
                  Color(0xFF1F2D46),
                  Color(0xFF151F32),
                ]
              : const [
                  Color(0xFF162033),
                  Color(0xFF111827),
                ],
        ),
        border: Border.all(
          color: alarm != null
              ? WakeQuestColors.accent.withValues(alpha: 0.35)
              : WakeQuestColors.borderDark,
        ),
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
                      ? WakeQuestColors.accent.withValues(alpha: 0.16)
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
                'Sekarang $_currentClock',
                style: const TextStyle(
                  fontSize: 12,
                  color: WakeQuestColors.textSecondaryDark,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (alarm != null) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  alarm.formattedTime,
                  style: const TextStyle(
                    fontSize: 42,
                    fontWeight: FontWeight.w700,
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
                        alarm.countdownText(now),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: WakeQuestColors.accentSoft,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        alarm.displayLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: WakeQuestColors.textSecondaryDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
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
