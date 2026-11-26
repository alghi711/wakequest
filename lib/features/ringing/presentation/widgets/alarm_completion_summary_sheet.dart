import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/features/ringing/models/alarm_ring_session.dart';
import 'package:wakequest/features/ringing/presentation/alarm_ring_page.dart';

class AlarmCompletionSummary {
  const AlarmCompletionSummary({
    required this.alarmLabel,
    required this.dismissedAt,
    required this.action,
    required this.snoozeCount,
    required this.challengesCompleted,
    required this.totalChallenges,
    this.challengeAttempts = 0,
    this.wakeUpCheckDelayMin = 0,
    this.wakeUpCheckPassed,
  });

  final String alarmLabel;
  final DateTime dismissedAt;
  final AlarmRingAction action;
  final int snoozeCount;
  final int challengesCompleted;
  final int totalChallenges;
  final int challengeAttempts;
  final int wakeUpCheckDelayMin;
  final bool? wakeUpCheckPassed;

  factory AlarmCompletionSummary.fromRingResult(
    AlarmRingResult result, {
    DateTime? dismissedAt,
    int? challengesCompleted,
    int challengeAttempts = 0,
    bool? wakeUpCheckPassed,
  }) {
    final alarm = result.session.alarm;
    final total = alarm.challenges.length;
    final completed = challengesCompleted ??
        (result.action == AlarmRingAction.startChallenge ? total : 0);
    return AlarmCompletionSummary(
      alarmLabel: alarm.displayLabel,
      dismissedAt: dismissedAt ?? DateTime.now(),
      action: result.action,
      snoozeCount: result.session.snoozeUsed,
      challengesCompleted: completed,
      totalChallenges: total,
      challengeAttempts: challengeAttempts,
      wakeUpCheckDelayMin: alarm.wakeupCheckDelayMin,
      wakeUpCheckPassed: wakeUpCheckPassed,
    );
  }

  factory AlarmCompletionSummary.mockSample({DateTime? now}) {
    return AlarmCompletionSummary(
      alarmLabel: 'Bangun Subuh & Olahraga',
      dismissedAt: now ?? DateTime(2026, 11, 26, 5, 32, 0),
      action: AlarmRingAction.startChallenge,
      snoozeCount: 1,
      challengesCompleted: 2,
      totalChallenges: 2,
      challengeAttempts: 3,
      wakeUpCheckDelayMin: 5,
      wakeUpCheckPassed: true,
    );
  }
}

/// Neo-Brutalist Pop summary sheet shown after an alarm session concludes
/// (dismissed, challenges solved, snoozed, or emergency stopped).
class AlarmCompletionSummarySheet extends StatelessWidget {
  const AlarmCompletionSummarySheet({
    super.key,
    required this.summary,
    this.onStartMorningRoutine,
    this.onDone,
  });

  final AlarmCompletionSummary summary;
  final VoidCallback? onStartMorningRoutine;
  final VoidCallback? onDone;

  static Future<void> show(
    BuildContext context, {
    required AlarmCompletionSummary summary,
    VoidCallback? onStartMorningRoutine,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: AlarmCompletionSummarySheet(
          summary: summary,
          onStartMorningRoutine: onStartMorningRoutine == null
              ? null
              : () {
                  Navigator.of(ctx).pop();
                  onStartMorningRoutine();
                },
          onDone: () => Navigator.of(ctx).pop(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEmergency = summary.action == AlarmRingAction.emergencyStopped;
    final isSnoozed = summary.action == AlarmRingAction.snoozed;

    final tabColor = isEmergency
        ? WakeQuestColors.popPink
        : (isSnoozed ? WakeQuestColors.popSky : WakeQuestColors.popGreen);
    final tabLabel = isEmergency
        ? 'PENGHENTIAN DARURAT'
        : (isSnoozed ? 'ALARM DITUNDA' : 'ALARM SELESAI');
    final headline = isEmergency
        ? 'Alarm Dihentikan Darurat'
        : (isSnoozed ? 'Alarm Ditunda Sementara' : 'Selamat Pagi! Kamu Bangun');
    final challengeMetric = summary.totalChallenges == 0
        ? 'Tanpa'
        : (isEmergency
            ? 'Dilewati'
            : '${summary.challengesCompleted}/${summary.totalChallenges}');

    return SafeArea(
      child: SingleChildScrollView(
        child: BrutalFolderCard(
          key: const Key('alarm-completion-summary-card'),
          tabColor: tabColor,
          tabLabel: tabLabel,
          bodyColor: WakeQuestColors.card,
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  BrutalIconSquare(
                    icon: isEmergency
                        ? Icons.emergency_rounded
                        : (isSnoozed
                            ? Icons.snooze_rounded
                            : Icons.wb_sunny_rounded),
                    color: tabColor,
                    size: 44,
                    iconSize: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          headline,
                          key: const Key('summary-headline'),
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            color: WakeQuestColors.ink,
                          ),
                        ),
                        Text(
                          summary.alarmLabel,
                          key: const Key('summary-alarm-label'),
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
              Row(
                children: [
                  Expanded(
                    child: _SummaryMetricTile(
                      key: const Key('summary-metric-time'),
                      label: 'Waktu',
                      value: AlarmRingSession.formatClockHm(summary.dismissedAt),
                      accent: WakeQuestColors.popYellow,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SummaryMetricTile(
                      key: const Key('summary-metric-snooze'),
                      label: 'Snooze',
                      value: '${summary.snoozeCount}x',
                      accent: WakeQuestColors.popSky,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SummaryMetricTile(
                      key: const Key('summary-metric-challenge'),
                      label: 'Tantangan',
                      value: challengeMetric,
                      accent: WakeQuestColors.popLime,
                    ),
                  ),
                ],
              ),
              if (summary.wakeUpCheckDelayMin > 0 && !isSnoozed) ...[
                const SizedBox(height: 12),
                Container(
                  key: const Key('summary-wakeup-check-status'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: WakeQuestColors.surfaceTint,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: WakeQuestColors.ink, width: 1.6),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        summary.wakeUpCheckPassed == true
                            ? Icons.verified_rounded
                            : Icons.schedule_rounded,
                        size: 17,
                        color: WakeQuestColors.ink,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          summary.wakeUpCheckPassed == true
                              ? 'Wake-up Check terkonfirmasi · Kamu benar-benar terjaga!'
                              : 'Wake-up Check akan muncul dalam +${summary.wakeUpCheckDelayMin} menit.',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: WakeQuestColors.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              if (onStartMorningRoutine != null && !isSnoozed) ...[
                SizedBox(
                  height: 46,
                  child: FilledButton.icon(
                    key: const Key('summary-open-routine-button'),
                    onPressed: onStartMorningRoutine,
                    style: FilledButton.styleFrom(
                      backgroundColor: WakeQuestColors.popLime,
                      foregroundColor: WakeQuestColors.ink,
                    ),
                    icon: const Icon(Icons.checklist_rounded, size: 19),
                    label: const Text('Lanjut ke Rutinitas Pagi'),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              SizedBox(
                height: 46,
                child: OutlinedButton(
                  key: const Key('summary-done-button'),
                  onPressed: onDone ?? () => Navigator.of(context).maybePop(),
                  child: const Text('Selesai'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryMetricTile extends StatelessWidget {
  const _SummaryMetricTile({
    super.key,
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: WakeQuestColors.ink, width: 1.8),
      ),
      child: Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: WakeQuestColors.ink,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: WakeQuestColors.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}
