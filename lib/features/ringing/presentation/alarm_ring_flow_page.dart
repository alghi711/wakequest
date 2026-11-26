import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/features/challenges/models/challenge_run_state.dart';
import 'package:wakequest/features/challenges/presentation/challenge_runner_page.dart';
import 'package:wakequest/features/challenges/presentation/widgets/math_challenge_panel.dart';
import 'package:wakequest/features/ringing/models/alarm_ring_session.dart';
import 'package:wakequest/features/ringing/presentation/alarm_ring_page.dart';
import 'package:wakequest/features/ringing/presentation/widgets/alarm_completion_summary_sheet.dart';

enum _AlarmFlowStage {
  ringing,
  solvingChallenges,
  completed,
}

/// Unified end-to-end WakeQuest Alarm Ring Flow coordinating:
/// `AlarmRingPage` -> `ChallengeRunnerPage` -> `AlarmCompletionSummarySheet`,
/// with instant Emergency Stop accessible at every stage without solving challenges.
class AlarmRingFlowPage extends StatefulWidget {
  const AlarmRingFlowPage({
    super.key,
    this.initialSession,
    this.initialNow,
    this.fullScreenIntentGranted = true,
    this.onRequestFullScreenPermission,
    this.mathProblemsOverride,
    this.memorySequenceOverride,
    this.memoryAutoHide = true,
    this.typingSentenceOverride,
    this.puzzleBoardOverride,
    this.onFlowCompleted,
    this.onEmergencyStopTriggered,
    this.onStartMorningRoutine,
  });

  final AlarmRingSession? initialSession;
  final DateTime? initialNow;
  final bool fullScreenIntentGranted;
  final VoidCallback? onRequestFullScreenPermission;
  final List<MathProblem>? mathProblemsOverride;
  final List<int>? memorySequenceOverride;
  final bool memoryAutoHide;
  final String? typingSentenceOverride;
  final List<int>? puzzleBoardOverride;
  final ValueChanged<AlarmCompletionSummary>? onFlowCompleted;
  final ValueChanged<AlarmRingSession>? onEmergencyStopTriggered;
  final VoidCallback? onStartMorningRoutine;

  @override
  State<AlarmRingFlowPage> createState() => _AlarmRingFlowPageState();
}

class _AlarmRingFlowPageState extends State<AlarmRingFlowPage> {
  late AlarmRingSession _ringSession;
  _AlarmFlowStage _stage = _AlarmFlowStage.ringing;
  AlarmCompletionSummary? _summary;

  @override
  void initState() {
    super.initState();
    _ringSession = widget.initialSession ??
        AlarmRingSession.mockSample(now: widget.initialNow);
  }

  void _enterChallenges(AlarmRingSession current) {
    setState(() {
      _ringSession = current;
      _stage = _AlarmFlowStage.solvingChallenges;
    });
  }

  void _completeDirectly(AlarmRingSession current) {
    final stopped = current.copyWith(isSoundPlaying: false, isVibrating: false);
    final summary = AlarmCompletionSummary(
      alarmLabel: stopped.alarm.displayLabel,
      dismissedAt: widget.initialNow ?? DateTime.now(),
      action: AlarmRingAction.dismissDirect,
      snoozeCount: stopped.snoozeUsed,
      challengesCompleted: 0,
      totalChallenges: stopped.alarm.challenges.length,
      wakeUpCheckDelayMin: stopped.alarm.wakeupCheckDelayMin,
    );
    _finishWithSummary(stopped, summary);
  }

  void _handleSnoozed(AlarmRingSession updated) {
    final summary = AlarmCompletionSummary(
      alarmLabel: updated.alarm.displayLabel,
      dismissedAt: widget.initialNow ?? DateTime.now(),
      action: AlarmRingAction.snoozed,
      snoozeCount: updated.snoozeUsed,
      challengesCompleted: 0,
      totalChallenges: updated.alarm.challenges.length,
      wakeUpCheckDelayMin: 0,
    );
    _finishWithSummary(updated, summary);
  }

  void _handleEmergencyFromRing(AlarmRingSession stopped) {
    widget.onEmergencyStopTriggered?.call(stopped);
    final summary = AlarmCompletionSummary(
      alarmLabel: stopped.alarm.displayLabel,
      dismissedAt: widget.initialNow ?? DateTime.now(),
      action: AlarmRingAction.emergencyStopped,
      snoozeCount: stopped.snoozeUsed,
      challengesCompleted: 0,
      totalChallenges: stopped.alarm.challenges.length,
      wakeUpCheckDelayMin: 0,
    );
    _finishWithSummary(stopped, summary);
  }

  void _handleChallengeResult(ChallengeRunResult result) {
    final stopped = _ringSession.copyWith(
      isSoundPlaying: false,
      isVibrating: false,
    );
    if (result.emergencyStopped) {
      widget.onEmergencyStopTriggered?.call(stopped);
    }
    final summary = AlarmCompletionSummary(
      alarmLabel: stopped.alarm.displayLabel,
      dismissedAt: widget.initialNow ?? result.completedAt,
      action: result.emergencyStopped
          ? AlarmRingAction.emergencyStopped
          : AlarmRingAction.startChallenge,
      snoozeCount: stopped.snoozeUsed,
      challengesCompleted: result.completedCount,
      totalChallenges: result.totalCount,
      challengeAttempts: result.totalAttempts,
      wakeUpCheckDelayMin:
          result.emergencyStopped ? 0 : stopped.alarm.wakeupCheckDelayMin,
    );
    _finishWithSummary(stopped, summary);
  }

  void _finishWithSummary(
    AlarmRingSession finalSession,
    AlarmCompletionSummary summary,
  ) {
    setState(() {
      _ringSession = finalSession;
      _summary = summary;
      _stage = _AlarmFlowStage.completed;
    });
    widget.onFlowCompleted?.call(summary);
  }

  void _closeFlow() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(_summary);
    }
  }

  @override
  Widget build(BuildContext context) {
    switch (_stage) {
      case _AlarmFlowStage.ringing:
        return AlarmRingPage(
          session: _ringSession,
          initialNow: widget.initialNow,
          fullScreenIntentGranted: widget.fullScreenIntentGranted,
          onRequestFullScreenPermission: widget.onRequestFullScreenPermission,
          onStartChallenge: _enterChallenges,
          onDismissDirect: _completeDirectly,
          onSnooze: _handleSnoozed,
          onEmergencyStop: _handleEmergencyFromRing,
        );
      case _AlarmFlowStage.solvingChallenges:
        return ChallengeRunnerPage(
          session: ChallengeRunSession.fromAlarm(_ringSession.alarm),
          mathProblemsOverride: widget.mathProblemsOverride,
          memorySequenceOverride: widget.memorySequenceOverride,
          memoryAutoHide: widget.memoryAutoHide,
          typingSentenceOverride: widget.typingSentenceOverride,
          puzzleBoardOverride: widget.puzzleBoardOverride,
          onCompleted: _handleChallengeResult,
        );
      case _AlarmFlowStage.completed:
        return Scaffold(
          backgroundColor: WakeQuestColors.canvas,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: AlarmCompletionSummarySheet(
                    summary: _summary!,
                    onStartMorningRoutine: widget.onStartMorningRoutine,
                    onDone: _closeFlow,
                  ),
                ),
              ),
            ),
          ),
        );
    }
  }
}
