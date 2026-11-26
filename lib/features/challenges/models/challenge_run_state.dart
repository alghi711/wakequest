import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';

class ChallengeStepResult {
  const ChallengeStepResult({
    required this.challenge,
    required this.completed,
    required this.attempts,
    this.skipped = false,
  });

  final AlarmChallengeConfig challenge;
  final bool completed;
  final int attempts;
  final bool skipped;
}

class ChallengeRunResult {
  const ChallengeRunResult({
    required this.allCompleted,
    required this.emergencyStopped,
    required this.totalAttempts,
    required this.completedCount,
    required this.totalCount,
    required this.steps,
    required this.completedAt,
    this.skippedCount = 0,
  });

  final bool allCompleted;
  final bool emergencyStopped;
  final int totalAttempts;
  final int completedCount;
  final int totalCount;
  final List<ChallengeStepResult> steps;
  final DateTime completedAt;
  final int skippedCount;
}

class ChallengeRunSession {
  const ChallengeRunSession({
    required this.alarmLabel,
    required this.challenges,
    this.currentIndex = 0,
    this.attemptsByStep = const <int, int>{},
    this.completedSteps = const <int>{},
    this.skippedSteps = const <int>{},
  });

  final String alarmLabel;
  final List<AlarmChallengeConfig> challenges;
  final int currentIndex;
  final Map<int, int> attemptsByStep;
  final Set<int> completedSteps;
  final Set<int> skippedSteps;

  factory ChallengeRunSession.fromAlarm(Alarm alarm) {
    final sorted = List<AlarmChallengeConfig>.from(alarm.challenges)
      ..sort((a, b) => a.sequenceOrder.compareTo(b.sequenceOrder));
    return ChallengeRunSession(
      alarmLabel: alarm.displayLabel,
      challenges: sorted.isNotEmpty
          ? List<AlarmChallengeConfig>.unmodifiable(sorted)
          : const [
              AlarmChallengeConfig(
                id: 1,
                type: ChallengeType.math,
                difficulty: ChallengeDifficulty.easy,
                sequenceOrder: 1,
              ),
            ],
    );
  }

  factory ChallengeRunSession.mockSample() {
    return const ChallengeRunSession(
      alarmLabel: 'Bangun Subuh & Olahraga',
      challenges: [
        AlarmChallengeConfig(
          id: 1,
          type: ChallengeType.math,
          difficulty: ChallengeDifficulty.medium,
          sequenceOrder: 1,
        ),
        AlarmChallengeConfig(
          id: 2,
          type: ChallengeType.memory,
          difficulty: ChallengeDifficulty.easy,
          sequenceOrder: 2,
        ),
        AlarmChallengeConfig(
          id: 3,
          type: ChallengeType.typing,
          difficulty: ChallengeDifficulty.easy,
          sequenceOrder: 3,
        ),
      ],
    );
  }

  int get totalCount => challenges.length;
  int get completedCount => completedSteps.length;
  int get skippedCount => skippedSteps.length;
  int get resolvedCount => completedSteps.length + skippedSteps.length;
  bool get isLastStep => currentIndex >= challenges.length - 1;
  bool get allCompleted =>
      challenges.isNotEmpty && resolvedCount >= challenges.length;
  double get progressFraction =>
      challenges.isEmpty ? 1.0 : resolvedCount / challenges.length;

  AlarmChallengeConfig get currentChallenge =>
      challenges[currentIndex.clamp(0, challenges.length - 1)];

  int attemptsForStep(int index) => attemptsByStep[index] ?? 0;

  int get totalAttempts =>
      attemptsByStep.values.fold<int>(0, (sum, count) => sum + count);

  ChallengeRunSession recordAttempt(int stepIndex) {
    final updated = Map<int, int>.from(attemptsByStep);
    updated[stepIndex] = (updated[stepIndex] ?? 0) + 1;
    return ChallengeRunSession(
      alarmLabel: alarmLabel,
      challenges: challenges,
      currentIndex: currentIndex,
      attemptsByStep: Map<int, int>.unmodifiable(updated),
      completedSteps: completedSteps,
      skippedSteps: skippedSteps,
    );
  }

  ChallengeRunSession markStepCompleted(int stepIndex) {
    final updatedAttempts = Map<int, int>.from(attemptsByStep);
    updatedAttempts[stepIndex] = (updatedAttempts[stepIndex] ?? 0) + 1;
    final updatedCompleted = Set<int>.from(completedSteps)..add(stepIndex);
    final nextIndex =
        stepIndex + 1 < challenges.length ? stepIndex + 1 : stepIndex;

    return ChallengeRunSession(
      alarmLabel: alarmLabel,
      challenges: challenges,
      currentIndex: nextIndex,
      attemptsByStep: Map<int, int>.unmodifiable(updatedAttempts),
      completedSteps: Set<int>.unmodifiable(updatedCompleted),
      skippedSteps: skippedSteps,
    );
  }

  ChallengeRunSession markStepSkipped(int stepIndex) {
    if (stepIndex < 0 || stepIndex >= challenges.length) return this;
    if (challenges[stepIndex].isRequired) return this;

    final updatedSkipped = Set<int>.from(skippedSteps)..add(stepIndex);
    final nextIndex =
        stepIndex + 1 < challenges.length ? stepIndex + 1 : stepIndex;

    return ChallengeRunSession(
      alarmLabel: alarmLabel,
      challenges: challenges,
      currentIndex: nextIndex,
      attemptsByStep: attemptsByStep,
      completedSteps: completedSteps,
      skippedSteps: Set<int>.unmodifiable(updatedSkipped),
    );
  }

  ChallengeRunResult toResult({
    required bool emergencyStopped,
    DateTime? completedAt,
  }) {
    final steps = <ChallengeStepResult>[
      for (var i = 0; i < challenges.length; i++)
        ChallengeStepResult(
          challenge: challenges[i],
          completed: completedSteps.contains(i),
          skipped: skippedSteps.contains(i),
          attempts: attemptsForStep(i),
        ),
    ];
    return ChallengeRunResult(
      allCompleted: !emergencyStopped && allCompleted,
      emergencyStopped: emergencyStopped,
      totalAttempts: totalAttempts,
      completedCount: completedCount,
      skippedCount: skippedCount,
      totalCount: totalCount,
      steps: List<ChallengeStepResult>.unmodifiable(steps),
      completedAt: completedAt ?? DateTime.now(),
    );
  }
}
