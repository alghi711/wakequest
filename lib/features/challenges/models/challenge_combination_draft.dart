import 'package:wakequest/core/models/alarm_challenge.dart';

/// Immutable draft model for configuring a multi-challenge combination chain
/// attached to an alarm.
class ChallengeCombinationDraft {
  const ChallengeCombinationDraft({
    required this.alarmLabel,
    required this.steps,
    this.maxSteps = 5,
  });

  final String alarmLabel;
  final List<AlarmChallengeConfig> steps;
  final int maxSteps;

  factory ChallengeCombinationDraft.mockSample() {
    return const ChallengeCombinationDraft(
      alarmLabel: 'Bangun Subuh & Olahraga',
      steps: [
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
      ],
    );
  }

  int get stepCount => steps.length;
  int get requiredCount => steps.where((s) => s.isRequired).length;
  bool get isAtLimit => steps.length >= maxSteps;

  int get estimatedDurationSeconds {
    return steps.fold<int>(0, (sum, step) {
      final base = switch (step.type) {
        ChallengeType.math => 20,
        ChallengeType.memory => 25,
        ChallengeType.puzzle => 35,
        ChallengeType.typing => 25,
        ChallengeType.qr => 30,
        ChallengeType.photo => 30,
      };
      final mult = switch (step.difficulty) {
        ChallengeDifficulty.easy => 0.8,
        ChallengeDifficulty.medium => 1.0,
        ChallengeDifficulty.hard => 1.4,
      };
      return sum + (base * mult).round();
    });
  }

  String get formattedEstimatedDuration {
    final secs = estimatedDurationSeconds;
    if (secs == 0) return '0 dtk';
    if (secs < 60) return '~$secs dtk';
    final mins = secs ~/ 60;
    final rem = secs % 60;
    return rem == 0 ? '~$mins mnt' : '~$mins mnt $rem dtk';
  }

  String get intensityLabel {
    if (steps.isEmpty) return 'Tanpa Tantangan';
    final weight = steps.fold<int>(0, (sum, step) {
      return sum +
          switch (step.difficulty) {
            ChallengeDifficulty.easy => 1,
            ChallengeDifficulty.medium => 2,
            ChallengeDifficulty.hard => 3,
          };
    });
    if (weight <= 2) return 'Ringan';
    if (weight <= 5) return 'Seimbang';
    return 'Super Bangun';
  }

  ChallengeCombinationDraft copyWith({
    String? alarmLabel,
    List<AlarmChallengeConfig>? steps,
    int? maxSteps,
  }) {
    final normalized = steps == null
        ? this.steps
        : List<AlarmChallengeConfig>.unmodifiable([
            for (var i = 0; i < steps.length; i++)
              steps[i].copyWith(sequenceOrder: i + 1),
          ]);
    return ChallengeCombinationDraft(
      alarmLabel: alarmLabel ?? this.alarmLabel,
      steps: normalized,
      maxSteps: maxSteps ?? this.maxSteps,
    );
  }
}
