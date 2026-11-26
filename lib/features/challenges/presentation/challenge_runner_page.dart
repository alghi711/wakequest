import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/features/challenges/models/challenge_run_state.dart';
import 'package:wakequest/features/challenges/presentation/widgets/challenge_feedback_bar.dart';
import 'package:wakequest/features/challenges/presentation/widgets/math_challenge_panel.dart';
import 'package:wakequest/features/challenges/presentation/widgets/memory_challenge_panel.dart';
import 'package:wakequest/features/challenges/presentation/widgets/puzzle_challenge_panel.dart';
import 'package:wakequest/features/challenges/presentation/widgets/typing_challenge_panel.dart';
import 'package:wakequest/features/challenges/state/challenge_run_controller.dart';
import 'package:wakequest/features/ringing/presentation/widgets/emergency_stop_control.dart';

/// Full-screen WakeQuest Challenge Runner host page.
/// Runs one or more ordered challenges in sequence while keeping Emergency Stop
/// permanently accessible without completing any challenge.
class ChallengeRunnerPage extends StatefulWidget {
  const ChallengeRunnerPage({
    super.key,
    this.session,
    this.controller,
    this.onCompleted,
    this.mathProblemsOverride,
    this.memorySequenceOverride,
    this.memoryAutoHide = true,
    this.typingSentenceOverride,
    this.puzzleBoardOverride,
  });

  final ChallengeRunSession? session;
  final ChallengeRunController? controller;
  final ValueChanged<ChallengeRunResult>? onCompleted;
  final List<MathProblem>? mathProblemsOverride;
  final List<int>? memorySequenceOverride;
  final bool memoryAutoHide;
  final String? typingSentenceOverride;
  final List<int>? puzzleBoardOverride;

  @override
  State<ChallengeRunnerPage> createState() => _ChallengeRunnerPageState();
}

class _ChallengeRunnerPageState extends State<ChallengeRunnerPage> {
  late final ChallengeRunController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ??
        ChallengeRunController(initialSession: widget.session);
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  void _completeCurrentStep() {
    final result = _controller.completeCurrentStep();
    if (result != null) {
      _finishWithResult(result);
    }
  }

  void _skipOptionalStep() {
    final result = _controller.skipCurrentOptionalStep();
    if (result != null) {
      _finishWithResult(result);
    }
  }

  void _recordWrongAttempt(String feedback) {
    _controller.recordWrongAttempt(feedback);
  }

  void _retryCurrentStep() {
    _controller.retryCurrentStep();
  }

  void _handleEmergencyStop() {
    final result = _controller.triggerEmergencyStop();
    _finishWithResult(result);
  }

  void _finishWithResult(ChallengeRunResult result) {
    if (widget.onCompleted != null) {
      widget.onCompleted!(result);
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(result);
    }
  }

  Color _accentForType(ChallengeType type) {
    return switch (type) {
      ChallengeType.math => WakeQuestColors.popYellow,
      ChallengeType.memory => WakeQuestColors.popPurple,
      ChallengeType.puzzle => WakeQuestColors.popSky,
      ChallengeType.typing => WakeQuestColors.popLime,
      ChallengeType.qr => WakeQuestColors.popGreen,
      ChallengeType.photo => WakeQuestColors.popPeach,
    };
  }

  Widget _buildChallengeBody(
    ChallengeRunSession session,
    AlarmChallengeConfig active,
  ) {
    final stepKey = ValueKey(
      'step-${session.currentIndex}-${active.type.code}-${_controller.stepRetryEpoch}',
    );
    switch (active.type) {
      case ChallengeType.math:
        return MathChallengePanel(
          key: stepKey,
          difficulty: active.difficulty,
          problemsOverride: widget.mathProblemsOverride,
          onCompleted: _completeCurrentStep,
          onWrongAttempt: _recordWrongAttempt,
        );
      case ChallengeType.memory:
        return MemoryChallengePanel(
          key: stepKey,
          difficulty: active.difficulty,
          sequenceOverride: widget.memorySequenceOverride,
          autoHide: widget.memoryAutoHide,
          onCompleted: _completeCurrentStep,
          onWrongAttempt: _recordWrongAttempt,
        );
      case ChallengeType.typing:
        return TypingChallengePanel(
          key: stepKey,
          difficulty: active.difficulty,
          sentenceOverride: widget.typingSentenceOverride,
          onCompleted: _completeCurrentStep,
          onWrongAttempt: _recordWrongAttempt,
        );
      case ChallengeType.puzzle:
        return PuzzleChallengePanel(
          key: stepKey,
          difficulty: active.difficulty,
          initialBoardOverride: widget.puzzleBoardOverride,
          onCompleted: _completeCurrentStep,
          onWrongAttempt: _recordWrongAttempt,
        );
      case ChallengeType.qr:
      case ChallengeType.photo:
        return _MockChallengeBody(
          key: stepKey,
          challenge: active,
          onSimulateSuccess: _completeCurrentStep,
          onSimulateWrong: () => _recordWrongAttempt(
            'Jawaban belum tepat. Coba lagi!',
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final session = _controller.session;
        final active = session.currentChallenge;
        final stepNumber = session.currentIndex + 1;
        final accent = _accentForType(active.type);
        final statusMessage = _controller.statusMessage;

        return Scaffold(
          backgroundColor: WakeQuestColors.canvas,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Top header & sequence progress strip
                      Row(
                        children: [
                          const BrutalIconSquare(
                            icon: Icons.bolt_rounded,
                            color: WakeQuestColors.popYellow,
                            size: 42,
                            iconSize: 22,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Tantangan Bangun',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -0.4,
                                    color: WakeQuestColors.ink,
                                  ),
                                ),
                                Text(
                                  session.alarmLabel,
                                  key: const Key('challenge-runner-alarm-label'),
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
                          BrutalTag(
                            key: const Key('challenge-step-counter'),
                            label: 'Tahap $stepNumber/${session.totalCount}',
                            color: WakeQuestColors.popYellow,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Multi-challenge sequence bar
                      BrutalBox(
                        key: const Key('challenge-sequence-progress-bar'),
                        color: WakeQuestColors.card,
                        radius: 14,
                        shadowOffset: const Offset(3, 3),
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Progres ${session.completedCount} dari ${session.totalCount} selesai',
                                  key: const Key('challenge-progress-text'),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: WakeQuestColors.ink,
                                  ),
                                ),
                                Text(
                                  'Percobaan: ${session.totalAttempts}x',
                                  key: const Key('challenge-attempts-text'),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: WakeQuestColors.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (var i = 0; i < session.totalCount; i++)
                                  _SequenceStepChip(
                                    index: i + 1,
                                    challenge: session.challenges[i],
                                    isCompleted:
                                        session.completedSteps.contains(i),
                                    isActive: i == session.currentIndex &&
                                        !session.allCompleted,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Active challenge card
                      BrutalFolderCard(
                        key: const Key('active-challenge-card'),
                        tabColor: accent,
                        tabLabel:
                            '${active.type.label.toUpperCase()} · ${active.difficulty.label.toUpperCase()}',
                        bodyColor: WakeQuestColors.card,
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                BrutalIconSquare(
                                  icon: active.type.icon,
                                  color: accent,
                                  size: 46,
                                  iconSize: 24,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        active.type.title,
                                        key: const Key(
                                          'active-challenge-title',
                                        ),
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w900,
                                          color: WakeQuestColors.ink,
                                        ),
                                      ),
                                      Text(
                                        'Tingkat: ${active.difficulty.label} · Urutan #$stepNumber',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: WakeQuestColors.inkMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  key: const Key('challenge-reset-step-button'),
                                  tooltip: 'Ulangi tahap ini',
                                  onPressed: _retryCurrentStep,
                                  icon: const Icon(
                                    Icons.refresh_rounded,
                                    color: WakeQuestColors.ink,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),

                            // Modular challenge body per challenge type
                            _buildChallengeBody(session, active),

                            if (!active.isRequired) ...[
                              const SizedBox(height: 10),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton.icon(
                                  key: const Key(
                                    'challenge-skip-optional-button',
                                  ),
                                  onPressed: _skipOptionalStep,
                                  icon: const Icon(
                                    Icons.skip_next_rounded,
                                    size: 18,
                                  ),
                                  label: const Text(
                                    'Lewati Tahap Opsional',
                                    style: TextStyle(fontSize: 12.5),
                                  ),
                                ),
                              ),
                            ],

                            if (statusMessage != null) ...[
                              const SizedBox(height: 12),
                              ChallengeFeedbackBar(
                                kind: _controller.feedbackKind,
                                message: statusMessage,
                                stepAttempts: _controller.currentStepAttempts,
                                onRetryChallenge: _retryCurrentStep,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Emergency Stop always available on challenge screen too
                      EmergencyStopControl(
                        alarmLabel: session.alarmLabel,
                        onConfirmedEmergencyStop: _handleEmergencyStop,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SequenceStepChip extends StatelessWidget {
  const _SequenceStepChip({
    required this.index,
    required this.challenge,
    required this.isCompleted,
    required this.isActive,
  });

  final int index;
  final AlarmChallengeConfig challenge;
  final bool isCompleted;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final bg = isCompleted
        ? WakeQuestColors.popGreen
        : (isActive ? WakeQuestColors.popYellow : WakeQuestColors.surfaceTint);

    return Container(
      key: Key('sequence-step-chip-$index'),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: WakeQuestColors.ink, width: 1.6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isCompleted
                ? Icons.check_rounded
                : (isActive ? Icons.play_arrow_rounded : Icons.circle_outlined),
            size: 13,
            color: WakeQuestColors.ink,
          ),
          const SizedBox(width: 4),
          Text(
            '$index. ${challenge.type.label}',
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: WakeQuestColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _MockChallengeBody extends StatelessWidget {
  const _MockChallengeBody({
    super.key,
    required this.challenge,
    required this.onSimulateSuccess,
    required this.onSimulateWrong,
  });

  final AlarmChallengeConfig challenge;
  final VoidCallback onSimulateSuccess;
  final VoidCallback onSimulateWrong;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: WakeQuestColors.canvas,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: WakeQuestColors.ink, width: 1.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Simulasi ${challenge.type.label} (${challenge.difficulty.label})',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: WakeQuestColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Selesaikan tantangan aktif ini untuk lanjut ke tahap berikutnya atau mematikan alarm.',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: WakeQuestColors.inkMuted,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  key: const Key('challenge-mock-wrong-button'),
                  onPressed: onSimulateWrong,
                  child: const Text('Coba Salah'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  key: const Key('challenge-mock-solve-button'),
                  onPressed: onSimulateSuccess,
                  style: FilledButton.styleFrom(
                    backgroundColor: WakeQuestColors.popGreen,
                    foregroundColor: WakeQuestColors.ink,
                  ),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: const Text('Selesaikan Tahap'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
