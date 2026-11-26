import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/features/challenges/models/challenge_run_state.dart';
import 'package:wakequest/features/challenges/presentation/widgets/math_challenge_panel.dart';
import 'package:wakequest/features/challenges/presentation/widgets/memory_challenge_panel.dart';
import 'package:wakequest/features/challenges/presentation/widgets/puzzle_challenge_panel.dart';
import 'package:wakequest/features/challenges/presentation/widgets/typing_challenge_panel.dart';
import 'package:wakequest/features/ringing/presentation/widgets/emergency_stop_control.dart';

/// Full-screen WakeQuest Challenge Runner host page.
/// Runs one or more ordered challenges in sequence while keeping Emergency Stop
/// permanently accessible without completing any challenge.
class ChallengeRunnerPage extends StatefulWidget {
  const ChallengeRunnerPage({
    super.key,
    this.session,
    this.onCompleted,
    this.mathProblemsOverride,
    this.memorySequenceOverride,
    this.memoryAutoHide = true,
    this.typingSentenceOverride,
    this.puzzleBoardOverride,
  });

  final ChallengeRunSession? session;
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
  late ChallengeRunSession _session;
  String? _statusMessage;
  bool _statusIsError = false;

  @override
  void initState() {
    super.initState();
    _session = widget.session ?? ChallengeRunSession.mockSample();
  }

  void _completeCurrentStep() {
    final finishedIndex = _session.currentIndex;
    final wasLast = _session.isLastStep;
    final updated = _session.markStepCompleted(finishedIndex);

    setState(() {
      _session = updated;
      _statusIsError = false;
      _statusMessage = wasLast
          ? 'Semua tantangan selesai! Alarm berhasil dimatikan.'
          : 'Tantangan ${finishedIndex + 1} selesai! Lanjut ke tantangan berikutnya.';
    });

    if (updated.allCompleted) {
      final result = updated.toResult(emergencyStopped: false);
      if (widget.onCompleted != null) {
        widget.onCompleted!(result);
      } else if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(result);
      }
    }
  }

  void _recordWrongAttempt(String feedback) {
    setState(() {
      _session = _session.recordAttempt(_session.currentIndex);
      _statusIsError = true;
      _statusMessage = feedback;
    });
  }

  void _handleEmergencyStop() {
    final result = _session.toResult(emergencyStopped: true);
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

  Widget _buildChallengeBody(AlarmChallengeConfig active) {
    final stepKey = ValueKey('step-${_session.currentIndex}-${active.type.code}');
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
    final active = _session.currentChallenge;
    final stepNumber = _session.currentIndex + 1;
    final accent = _accentForType(active.type);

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
                      BrutalIconSquare(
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
                              _session.alarmLabel,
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
                        label: 'Tahap $stepNumber/${_session.totalCount}',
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
                              'Progres ${_session.completedCount} dari ${_session.totalCount} selesai',
                              key: const Key('challenge-progress-text'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: WakeQuestColors.ink,
                              ),
                            ),
                            Text(
                              'Percobaan: ${_session.totalAttempts}x',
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
                            for (var i = 0; i < _session.totalCount; i++)
                              _SequenceStepChip(
                                index: i + 1,
                                challenge: _session.challenges[i],
                                isCompleted:
                                    _session.completedSteps.contains(i),
                                isActive: i == _session.currentIndex &&
                                    !_session.allCompleted,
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
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    active.type.title,
                                    key: const Key('active-challenge-title'),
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
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Modular challenge body per challenge type
                        _buildChallengeBody(active),

                        if (_statusMessage != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            key: const Key('challenge-feedback-banner'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: _statusIsError
                                  ? WakeQuestColors.popPink
                                      .withValues(alpha: 0.25)
                                  : WakeQuestColors.popLime
                                      .withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: WakeQuestColors.ink,
                                width: 1.6,
                              ),
                            ),
                            child: Text(
                              _statusMessage!,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: WakeQuestColors.ink,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Emergency Stop always available on challenge screen too
                  EmergencyStopControl(
                    alarmLabel: _session.alarmLabel,
                    onConfirmedEmergencyStop: _handleEmergencyStop,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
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
