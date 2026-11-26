import 'package:flutter_test/flutter_test.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/services/challenges/puzzle_challenge_engine.dart';

void main() {
  test('every generated puzzle across all difficulties is mathematically solvable and unsolved',
      () {
    for (final diff in ChallengeDifficulty.values) {
      for (var seed = 1; seed <= 15; seed++) {
        final state = PuzzleChallengeEngine.generateBoard(diff, seed: seed);
        expect(state.board.length, 9);
        expect(PuzzleChallengeEngine.isSolvable(state.board), isTrue);
        expect(PuzzleChallengeEngine.isSolved(state.board), isFalse);
        expect(state.manhattanDistance, greaterThan(0));
      }
    }
  });

  test('detects unsolvable odd-inversion board accurately', () {
    // Swapping 1 and 2 creates 1 inversion (odd) => mathematically unsolvable
    expect(
      PuzzleChallengeEngine.isSolvable([2, 1, 3, 4, 5, 6, 7, 8, 0]),
      isFalse,
    );
    expect(
      PuzzleChallengeEngine.isSolvable([1, 2, 3, 4, 5, 6, 7, 0, 8]),
      isTrue,
    );
  });

  test('validates adjacent slides and detects solved state', () {
    const almostSolved = [1, 2, 3, 4, 5, 6, 7, 0, 8];

    final invalid = PuzzleChallengeEngine.trySlideTile(almostSolved, 0);
    expect(invalid.validMove, isFalse);
    expect(invalid.errorType, 'NON_ADJACENT_TILE');

    final solved = PuzzleChallengeEngine.trySlideTile(almostSolved, 8);
    expect(solved.validMove, isTrue);
    expect(solved.isSolved, isTrue);
    expect(solved.board, PuzzleChallengeEngine.solvedBoard);
  });
}
