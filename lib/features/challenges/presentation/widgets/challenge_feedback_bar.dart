import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';

enum ChallengeFeedbackKind {
  error,
  success,
  info,
}

/// Neo-Brutalist Pop feedback banner displayed inside ChallengeRunnerPage after
/// each answer attempt, including escalating retry guidance after repeated misses.
class ChallengeFeedbackBar extends StatelessWidget {
  const ChallengeFeedbackBar({
    super.key,
    required this.kind,
    required this.message,
    required this.stepAttempts,
    this.onRetryChallenge,
  });

  final ChallengeFeedbackKind kind;
  final String message;
  final int stepAttempts;
  final VoidCallback? onRetryChallenge;

  @override
  Widget build(BuildContext context) {
    final bgColor = switch (kind) {
      ChallengeFeedbackKind.error =>
        WakeQuestColors.popPink.withValues(alpha: 0.25),
      ChallengeFeedbackKind.success =>
        WakeQuestColors.popLime.withValues(alpha: 0.45),
      ChallengeFeedbackKind.info =>
        WakeQuestColors.popSky.withValues(alpha: 0.3),
    };

    final iconColor = switch (kind) {
      ChallengeFeedbackKind.error => WakeQuestColors.popPink,
      ChallengeFeedbackKind.success => WakeQuestColors.popGreen,
      ChallengeFeedbackKind.info => WakeQuestColors.popSky,
    };

    final icon = switch (kind) {
      ChallengeFeedbackKind.error => Icons.error_outline_rounded,
      ChallengeFeedbackKind.success => Icons.check_circle_rounded,
      ChallengeFeedbackKind.info => Icons.refresh_rounded,
    };

    final showHint = kind == ChallengeFeedbackKind.error && stepAttempts >= 2;

    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('challenge-feedback-banner'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: WakeQuestColors.ink, width: 1.8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BrutalIconSquare(
                  icon: icon,
                  color: iconColor,
                  size: 32,
                  iconSize: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        message,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: WakeQuestColors.ink,
                          height: 1.35,
                        ),
                      ),
                      if (kind == ChallengeFeedbackKind.error) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Percobaan gagal tahap ini: ${stepAttempts}x',
                          key: const Key('challenge-step-attempts-badge'),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: WakeQuestColors.inkMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (showHint) ...[
              const SizedBox(height: 8),
              const Text(
                'Tips: Tarik napas sebentar, cek lagi jawabanmu, atau tekan Coba Ulang untuk mengulang tahap ini.',
                key: Key('challenge-retry-hint'),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: WakeQuestColors.ink,
                ),
              ),
            ],
            if (kind == ChallengeFeedbackKind.error &&
                onRetryChallenge != null) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  key: const Key('challenge-retry-button'),
                  onPressed: onRetryChallenge,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: WakeQuestColors.card,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    minimumSize: const Size(0, 34),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text(
                    'Coba Ulang Tahap',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
