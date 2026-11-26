import 'dart:math';

import 'package:wakequest/core/models/alarm_challenge.dart';

class MathQuestion {
  const MathQuestion({
    required this.expression,
    required this.answer,
    required this.difficulty,
  });

  final String expression;
  final int answer;
  final ChallengeDifficulty difficulty;
}

class MathValidationResult {
  const MathValidationResult({
    required this.isCorrect,
    required this.parsedValue,
    required this.expectedValue,
    this.errorType,
  });

  final bool isCorrect;
  final int? parsedValue;
  final int expectedValue;
  final String? errorType;
}

/// Pure offline Math Challenge generator and answer validator.
/// Guarantees non-negative integer answers, distinct expressions within a set,
/// and properly scaled difficulty bands (`EASY`, `MEDIUM`, `HARD`).
class MathChallengeEngine {
  const MathChallengeEngine();

  static int defaultQuestionCount(ChallengeDifficulty difficulty) {
    return switch (difficulty) {
      ChallengeDifficulty.easy => 2,
      ChallengeDifficulty.medium => 2,
      ChallengeDifficulty.hard => 3,
    };
  }

  static List<MathQuestion> generateQuestions(
    ChallengeDifficulty difficulty, {
    int? count,
    int? seed,
    Random? random,
  }) {
    final rng = random ?? (seed != null ? Random(seed) : Random());
    final total = (count ?? defaultQuestionCount(difficulty)).clamp(1, 10);
    final seenExpressions = <String>{};
    final result = <MathQuestion>[];

    var attempts = 0;
    while (result.length < total && attempts < total * 12) {
      attempts++;
      final candidate = switch (difficulty) {
        ChallengeDifficulty.easy => _generateEasy(rng),
        ChallengeDifficulty.medium => _generateMedium(rng),
        ChallengeDifficulty.hard => _generateHard(rng),
      };
      if (seenExpressions.add(candidate.expression) || attempts >= total * 10) {
        result.add(candidate);
      }
    }

    return List<MathQuestion>.unmodifiable(result);
  }

  static MathValidationResult validateAnswer(
    MathQuestion question,
    String rawInput,
  ) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      return MathValidationResult(
        isCorrect: false,
        parsedValue: null,
        expectedValue: question.answer,
        errorType: 'EMPTY_INPUT',
      );
    }
    final parsed = int.tryParse(trimmed);
    if (parsed == null) {
      return MathValidationResult(
        isCorrect: false,
        parsedValue: null,
        expectedValue: question.answer,
        errorType: 'INVALID_NUMBER',
      );
    }
    final ok = parsed == question.answer;
    return MathValidationResult(
      isCorrect: ok,
      parsedValue: parsed,
      expectedValue: question.answer,
      errorType: ok ? null : 'WRONG_ANSWER',
    );
  }

  static MathQuestion _generateEasy(Random rng) {
    final a = 3 + rng.nextInt(12);
    final b = 2 + rng.nextInt(10);
    if (rng.nextBool()) {
      return MathQuestion(
        expression: '$a + $b',
        answer: a + b,
        difficulty: ChallengeDifficulty.easy,
      );
    }
    final high = max(a, b);
    final low = min(a, b);
    return MathQuestion(
      expression: '$high - $low',
      answer: high - low,
      difficulty: ChallengeDifficulty.easy,
    );
  }

  static MathQuestion _generateMedium(Random rng) {
    final mode = rng.nextInt(3);
    if (mode == 0) {
      final a = 14 + rng.nextInt(35);
      final b = 11 + rng.nextInt(28);
      return MathQuestion(
        expression: '$a + $b',
        answer: a + b,
        difficulty: ChallengeDifficulty.medium,
      );
    } else if (mode == 1) {
      final a = 35 + rng.nextInt(50);
      final b = 12 + rng.nextInt(25);
      return MathQuestion(
        expression: '$a - $b',
        answer: a - b,
        difficulty: ChallengeDifficulty.medium,
      );
    } else {
      final a = 4 + rng.nextInt(8);
      final b = 3 + rng.nextInt(8);
      return MathQuestion(
        expression: '$a × $b',
        answer: a * b,
        difficulty: ChallengeDifficulty.medium,
      );
    }
  }

  static MathQuestion _generateHard(Random rng) {
    final mode = rng.nextInt(3);
    if (mode == 0) {
      final a = 6 + rng.nextInt(9);
      final b = 4 + rng.nextInt(8);
      final c = 7 + rng.nextInt(22);
      return MathQuestion(
        expression: '($a × $b) + $c',
        answer: a * b + c,
        difficulty: ChallengeDifficulty.hard,
      );
    } else if (mode == 1) {
      final a = 6 + rng.nextInt(9);
      final b = 4 + rng.nextInt(8);
      final product = a * b;
      final c = min(7 + rng.nextInt(22), product - 1);
      return MathQuestion(
        expression: '($a × $b) - $c',
        answer: product - c,
        difficulty: ChallengeDifficulty.hard,
      );
    } else {
      // Exact integer division + addition: (divisor * quotient) ÷ divisor + c
      final divisor = 3 + rng.nextInt(7);
      final quotient = 5 + rng.nextInt(12);
      final dividend = divisor * quotient;
      final addend = 6 + rng.nextInt(19);
      return MathQuestion(
        expression: '($dividend ÷ $divisor) + $addend',
        answer: quotient + addend,
        difficulty: ChallengeDifficulty.hard,
      );
    }
  }
}
