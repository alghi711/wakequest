import 'package:flutter_test/flutter_test.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/services/challenges/math_challenge_engine.dart';

void main() {
  test('generates deterministic, non-negative, distinct questions for all difficulties',
      () {
    for (final diff in ChallengeDifficulty.values) {
      final setA = MathChallengeEngine.generateQuestions(diff, count: 5, seed: 77);
      final setB = MathChallengeEngine.generateQuestions(diff, count: 5, seed: 77);

      expect(setA, hasLength(5));
      expect(
        setA.map((q) => q.expression).toList(),
        setB.map((q) => q.expression).toList(),
      );
      expect(setA.map((q) => q.expression).toSet().length, 5);
      for (final q in setA) {
        expect(q.difficulty, diff);
        expect(q.answer, greaterThanOrEqualTo(0));
      }
    }
  });

  test('HARD difficulty produces compound expressions with parentheses', () {
    final hardSet = MathChallengeEngine.generateQuestions(
      ChallengeDifficulty.hard,
      count: 6,
      seed: 123,
    );
    for (final q in hardSet) {
      expect(q.expression, contains('('));
      expect(q.expression, contains(')'));
      expect(q.answer, greaterThan(0));
    }
  });

  test('validates empty, malformed, wrong, and exact answers accurately', () {
    const q = MathQuestion(
      expression: '(6 × 7) + 8',
      answer: 50,
      difficulty: ChallengeDifficulty.hard,
    );

    final empty = MathChallengeEngine.validateAnswer(q, '  ');
    expect(empty.isCorrect, isFalse);
    expect(empty.errorType, 'EMPTY_INPUT');

    final malformed = MathChallengeEngine.validateAnswer(q, '5a');
    expect(malformed.isCorrect, isFalse);
    expect(malformed.errorType, 'INVALID_NUMBER');

    final wrong = MathChallengeEngine.validateAnswer(q, '49');
    expect(wrong.isCorrect, isFalse);
    expect(wrong.errorType, 'WRONG_ANSWER');

    final correct = MathChallengeEngine.validateAnswer(q, ' 50 ');
    expect(correct.isCorrect, isTrue);
    expect(correct.errorType, isNull);
    expect(correct.parsedValue, 50);
  });
}
