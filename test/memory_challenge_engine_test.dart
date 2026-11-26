import 'package:flutter_test/flutter_test.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/services/challenges/memory_challenge_engine.dart';

void main() {
  test('scales sequence length, pool size, and memorize duration by difficulty',
      () {
    final easy = MemoryChallengeEngine.generatePuzzle(
      ChallengeDifficulty.easy,
      seed: 10,
    );
    final medium = MemoryChallengeEngine.generatePuzzle(
      ChallengeDifficulty.medium,
      seed: 10,
    );
    final hard = MemoryChallengeEngine.generatePuzzle(
      ChallengeDifficulty.hard,
      seed: 10,
    );

    expect(easy.sequence.length, 3);
    expect(easy.tilePoolSize, 4);
    expect(medium.sequence.length, 4);
    expect(medium.tilePoolSize, 4);
    expect(hard.sequence.length, 5);
    expect(hard.tilePoolSize, 6);
    expect(
      easy.memorizeDuration.inMilliseconds,
      greaterThan(hard.memorizeDuration.inMilliseconds),
    );

    for (final p in [easy, medium, hard]) {
      expect(p.sequence.toSet().length, greaterThanOrEqualTo(2));
      for (final v in p.sequence) {
        expect(v, inInclusiveRange(1, p.tilePoolSize));
      }
    }
  });

  test('validates incremental progress, mismatch, and exact completion', () {
    const expected = [2, 4, 1, 3];

    final step1 = MemoryChallengeEngine.validateProgress(expected, [2, 4]);
    expect(step1.status, MemoryCheckStatus.inProgress);
    expect(step1.matchedCount, 2);

    final wrong = MemoryChallengeEngine.validateProgress(expected, [2, 3]);
    expect(wrong.status, MemoryCheckStatus.mismatch);
    expect(wrong.mismatchIndex, 1);

    final done = MemoryChallengeEngine.validateProgress(expected, [2, 4, 1, 3]);
    expect(done.status, MemoryCheckStatus.completed);
    expect(done.matchedCount, 4);
  });
}
