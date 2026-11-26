import 'package:flutter_test/flutter_test.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/services/challenges/typing_challenge_engine.dart';

void main() {
  test('generates scaled sentences per difficulty and respects exclude filter',
      () {
    final easy = TypingChallengeEngine.generatePrompt(
      ChallengeDifficulty.easy,
      seed: 1,
    );
    final nextEasy = TypingChallengeEngine.generatePrompt(
      ChallengeDifficulty.easy,
      seed: 1,
      exclude: easy.sentence,
    );
    expect(easy.caseSensitive, isFalse);
    expect(nextEasy.sentence, isNot(easy.sentence));

    final hard = TypingChallengeEngine.generatePrompt(
      ChallengeDifficulty.hard,
      seed: 2,
    );
    expect(hard.caseSensitive, isTrue);
    expect(hard.sentence.length, greaterThan(easy.sentence.length));
  });

  test('evaluates case-insensitive on easy/medium and strict case on hard', () {
    const target = 'Bangun Tepat Waktu!';

    final easyOk = TypingChallengeEngine.evaluate(
      typed: '  bangun   tepat waktu! ',
      target: target,
      difficulty: ChallengeDifficulty.easy,
    );
    expect(easyOk.isExactMatch, isTrue);
    expect(easyOk.accuracyPercent, 100);

    final hardCaseWrong = TypingChallengeEngine.evaluate(
      typed: 'bangun tepat waktu!',
      target: target,
      difficulty: ChallengeDifficulty.hard,
    );
    expect(hardCaseWrong.isExactMatch, isFalse);
    expect(hardCaseWrong.errorType, 'CASE_MISMATCH');

    final incomplete = TypingChallengeEngine.evaluate(
      typed: 'Bangun Tepat',
      target: target,
      difficulty: ChallengeDifficulty.hard,
    );
    expect(incomplete.isExactMatch, isFalse);
    expect(incomplete.errorType, 'INCOMPLETE_TEXT');
    expect(incomplete.matchedPrefixLength, 12);

    final hardOk = TypingChallengeEngine.evaluate(
      typed: 'Bangun Tepat Waktu!',
      target: target,
      difficulty: ChallengeDifficulty.hard,
    );
    expect(hardOk.isExactMatch, isTrue);
    expect(hardOk.errorType, isNull);
  });
}
