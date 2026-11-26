import 'dart:async';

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

/// Sequential multi-challenge runner displaying a visual timeline rail,
/// elapsed timer, step transition banner, optional-step skip, and always-visible
/// Emergency Stop control.
class SequentialChallengeRunnerPage extends StatefulWidget {
  const SequentialChallengeRunnerPage({
    super.key,
    this.session,
    this.onFinished,
    this.isSimulationMode = false,
    this.autoTickElapsed = true,
    this.mathProblemsOverride,
    this.memorySequenceOverride,
    this.memoryAutoHide = true,
    this.typingSentenceOverride,
    this.puzzleBoardOverride,
  });

  final ChallengeRunSession? session;
  final ValueChanged<ChallengeRunResult>? onFinished;
  final bool isSimulationMode;
  final bool autoTickElapsed;
  final List<MathProblem>? mathProblemsOverride;
  final List<int>? memorySequenceOverride;
  final bool memoryAutoHide;
  final String? typingSentenceOverride;
  final List<int>? puzzleBoardOverride;

  @override
  State<SequentialChallengeRunnerPage> createState() =>
      _SequentialChallengeRunnerPageState();
}

class _SequentialChallengeRunnerPageState
    extends State<SequentialChallengeRunnerPage> {
  late final ChallengeRunController _controller;
  Timer? _elapsedTimer;
  int _elapsedSeconds = 0;
  final Map<int, int> _stepSeconds = <int, int>{};
  int _stepStartSecond = 0;

  @override
  void initState() {
    super.initState();
    _controller = ChallengeRunController(initialSession: widget.session);
    if (widget.autoTickElapsed) {
      _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted && !_controller.isFinished) {
          setState(() => _elapsedSeconds++);
        }
      });
    }
  }

  @override
  void dispose() {
    _elapsedTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  String _formatElapsed(int totalSeconds) {
    final mm = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final ss = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mm:$ss';
  }

  Color _accentFor(ChallengeType type) {
    return switch (type) {
      ChallengeType.math => WakeQuestColors.popYellow,
      ChallengeType.memory => WakeQuestColors.popPurple,
      ChallengeType.puzzle => WakeQuestColors.popSky,
      ChallengeType.typing => WakeQuestColors.popLime,
      ChallengeType.qr => WakeQuestColors.popGreen,
      ChallengeType.photo => WakeQuestColors.popPeach,
    };
  }

  void _handleStepSolved() {
    final idx = _controller.session.currentIndex;
    _stepSeconds[idx] = (_elapsedSeconds - _stepStartSecond).clamp(1, 3600);
    _stepStartSecond = _elapsedSeconds;

    final result = _controller.completeCurrentStep();
    if (result != null) {
      _elapsedTimer?.cancel();
      if (widget.onFinished != null) {
        widget.onFinished!(result);
      } else if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(result);
      }
    }
  }

  void _handleStepSkipped() {
    final result = _controller.skipCurrentOptionalStep();
    if (result != null) {
      _elapsedTimer?.cancel();
      if (widget.onFinished != null) {
        widget.onFinished!(result);
      } else if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(result);
      }
    }
  }

  void _handleEmergencyStop() {
    _elapsedTimer?.cancel();
    final result = _controller.triggerEmergencyStop();
    if (widget.onFinished != null) {
      widget.onFinished!(result);
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(result);
    }
  }

  Widget _buildActiveBody(
    ChallengeRunSession session,
    AlarmChallengeConfig active,
  ) {
    final stepKey = ValueKey(
      'seq-step-${session.currentIndex}-${active.type.code}-${_controller.stepRetryEpoch}',
    );
    switch (active.type) {
      case ChallengeType.math:
        return MathChallengePanel(
          key: stepKey,
          difficulty: active.difficulty,
          problemsOverride: widget.mathProblemsOverride,
          onCompleted: _handleStepSolved,
          onWrongAttempt: _controller.recordWrongAttempt,
        );
      case ChallengeType.memory:
        return MemoryChallengePanel(
          key: stepKey,
          difficulty: active.difficulty,
          sequenceOverride: widget.memorySequenceOverride,
          autoHide: widget.memoryAutoHide,
          onCompleted: _handleStepSolved,
          onWrongAttempt: _controller.recordWrongAttempt,
        );
      case ChallengeType.typing:
        return TypingChallengePanel(
          key: stepKey,
          difficulty: active.difficulty,
          sentenceOverride: widget.typingSentenceOverride,
          onCompleted: _handleStepSolved,
          onWrongAttempt: _controller.recordWrongAttempt,
        );
      case ChallengeType.puzzle:
        return PuzzleChallengePanel(
          key: stepKey,
          difficulty: active.difficulty,
          initialBoardOverride: widget.puzzleBoardOverride,
          onCompleted: _handleStepSolved,
          onWrongAttempt: _controller.recordWrongAttempt,
        );
      case ChallengeType.qr:
      case ChallengeType.photo:
        return Container(
          key: stepKey,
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
                'Simulasi ${active.type.title}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: WakeQuestColors.ink,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                active.type == ChallengeType.qr
                    ? 'Arahkan kamera ke QR Code terdaftar (mode simulasi lokal).'
                    : 'Ambil foto objek target dengan pengenalan lokal (mode simulasi).',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: WakeQuestColors.inkMuted,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const Key('seq-contextual-mock-solve'),
                onPressed: _handleStepSolved,
                style: FilledButton.styleFrom(
                  backgroundColor: WakeQuestColors.popGreen,
                  foregroundColor: WakeQuestColors.ink,
                ),
                icon: const Icon(Icons.check_rounded, size: 18),
                label: Text('Simulasikan ${active.type.label} Berhasil'),
              ),
            ],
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
        final accent = _accentFor(active.type);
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
                      // Header with optional simulation back button, elapsed stopwatch & step fraction
                      Row(
                        children: [
                          if (widget.isSimulationMode) ...[
                            BrutalSquareActionButton(
                              key: const Key('seq-simulation-back-button'),
                              icon: Icons.arrow_back_rounded,
                              tooltip: 'Kembali ke Pengaturan',
                              size: 40,
                              onTap: () {
                                _elapsedTimer?.cancel();
                                Navigator.of(context).maybePop();
                              },
                            ),
                            const SizedBox(width: 8),
                          ] else ...[
                            const BrutalIconSquare(
                              icon: Icons.layers_rounded,
                              color: WakeQuestColors.popYellow,
                              size: 42,
                              iconSize: 22,
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Tantangan Bangun',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    color: WakeQuestColors.ink,
                                  ),
                                ),
                                Text(
                                  session.alarmLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: WakeQuestColors.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          BrutalTag(
                            key: const Key('seq-elapsed-badge'),
                            icon: Icons.timer_outlined,
                            label: _formatElapsed(_elapsedSeconds),
                            color: WakeQuestColors.popSky.withValues(alpha: 0.4),
                          ),
                          const SizedBox(width: 6),
                          BrutalTag(
                            key: const Key('seq-step-fraction'),
                            label: '$stepNumber/${session.totalCount}',
                            color: WakeQuestColors.popYellow,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Sequential timeline rail + linear completion bar
                      BrutalBox(
                        key: const Key('seq-timeline-card'),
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
                                  'Rangkaian: ${session.resolvedCount}/${session.totalCount} selesai',
                                  key: const Key('seq-progress-label'),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: WakeQuestColors.ink,
                                  ),
                                ),
                                Text(
                                  'Percobaan: ${session.totalAttempts}x',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: WakeQuestColors.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Container(
                              height: 12,
                              decoration: BoxDecoration(
                                color: WakeQuestColors.surfaceTint,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: WakeQuestColors.ink,
                                  width: 1.6,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: FractionallySizedBox(
                                  alignment: Alignment.centerLeft,
                                  widthFactor: session.progressFraction
                                      .clamp(0.0, 1.0),
                                  child: Container(
                                    color: WakeQuestColors.popGreen,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                for (var i = 0; i < session.totalCount; i++) ...[
                                  _TimelineNodePill(
                                    index: i + 1,
                                    step: session.challenges[i],
                                    isDone: session.completedSteps.contains(i),
                                    isSkipped: session.skippedSteps.contains(i),
                                    isCurrent: i == session.currentIndex &&
                                        !session.allCompleted,
                                    secondsTaken: _stepSeconds[i],
                                  ),
                                  if (i < session.totalCount - 1)
                                    const Icon(
                                      Icons.arrow_forward_rounded,
                                      size: 13,
                                      color: WakeQuestColors.ink,
                                    ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Active step challenge card
                      BrutalFolderCard(
                        key: const Key('seq-active-card'),
                        tabColor: accent,
                        tabLabel:
                            'TAHAP $stepNumber · ${active.type.label.toUpperCase()}',
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                BrutalIconSquare(
                                  icon: active.type.icon,
                                  color: accent,
                                  size: 42,
                                  iconSize: 22,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        active.type.title,
                                        style: const TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w900,
                                          color: WakeQuestColors.ink,
                                        ),
                                      ),
                                      Text(
                                        '${active.difficulty.label} · ${active.isRequired ? 'Wajib' : 'Opsional'}',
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
                                  key: const Key('seq-retry-step-icon'),
                                  tooltip: 'Ulangi tahap ini',
                                  onPressed: _controller.retryCurrentStep,
                                  icon: const Icon(Icons.refresh_rounded),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            _buildActiveBody(session, active),
                            if (!active.isRequired) ...[
                              const SizedBox(height: 10),
                              Align(
                                alignment: Alignment.centerRight,
                                child: OutlinedButton.icon(
                                  key: const Key('seq-skip-optional-button'),
                                  onPressed: _handleStepSkipped,
                                  icon: const Icon(
                                    Icons.skip_next_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Lewati Tahap Opsional'),
                                ),
                              ),
                            ] else ...[
                              const SizedBox(height: 10),
                              const Text(
                                'Tahap wajib · Tidak bisa dilewati (gunakan Hentikan Darurat jika mendesak).',
                                key: Key('seq-required-notice'),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: WakeQuestColors.inkMuted,
                                ),
                              ),
                            ],
                            if (statusMessage != null) ...[
                              const SizedBox(height: 12),
                              ChallengeFeedbackBar(
                                kind: _controller.feedbackKind,
                                message: statusMessage,
                                stepAttempts: _controller.currentStepAttempts,
                                onRetryChallenge: _controller.retryCurrentStep,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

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

class _TimelineNodePill extends StatelessWidget {
  const _TimelineNodePill({
    required this.index,
    required this.step,
    required this.isDone,
    required this.isSkipped,
    required this.isCurrent,
    this.secondsTaken,
  });

  final int index;
  final AlarmChallengeConfig step;
  final bool isDone;
  final bool isSkipped;
  final bool isCurrent;
  final int? secondsTaken;

  @override
  Widget build(BuildContext context) {
    final bg = isDone
        ? WakeQuestColors.popGreen
        : (isSkipped
            ? WakeQuestColors.popSky.withValues(alpha: 0.45)
            : (isCurrent
                ? WakeQuestColors.popYellow
                : WakeQuestColors.surfaceTint));

    return Container(
      key: Key('seq-node-$index'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: WakeQuestColors.ink, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isDone
                ? Icons.check_rounded
                : (isSkipped
                    ? Icons.skip_next_rounded
                    : (isCurrent
                        ? Icons.play_arrow_rounded
                        : Icons.circle_outlined)),
            size: 13,
            color: WakeQuestColors.ink,
          ),
          const SizedBox(width: 4),
          Text(
            isSkipped
                ? '$index. ${step.type.label} (Lewati)'
                : (isDone && secondsTaken != null
                    ? '$index. ${step.type.label} (${secondsTaken}s)'
                    : '$index. ${step.type.label}'),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: WakeQuestColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}
