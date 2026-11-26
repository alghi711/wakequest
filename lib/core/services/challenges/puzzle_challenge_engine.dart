import 'dart:math';

import 'package:wakequest/core/models/alarm_challenge.dart';

class PuzzleBoardState {
  const PuzzleBoardState({
    required this.board,
    required this.difficulty,
    required this.shuffleSteps,
    required this.manhattanDistance,
  });

  final List<int> board;
  final ChallengeDifficulty difficulty;
  final int shuffleSteps;
  final int manhattanDistance;
}

class PuzzleMoveResult {
  const PuzzleMoveResult({
    required this.validMove,
    required this.board,
    required this.isSolved,
    this.errorType,
  });

  final bool validMove;
  final List<int> board;
  final bool isSolved;
  final String? errorType;
}

/// Pure offline 3x3 sliding-tile Puzzle Challenge generator and move validator.
/// Guarantees every generated board is mathematically solvable (even inversion count)
/// and never starts in an already-solved state.
class PuzzleChallengeEngine {
  const PuzzleChallengeEngine();

  static const int gridSize = 3;
  static const List<int> solvedBoard = <int>[1, 2, 3, 4, 5, 6, 7, 8, 0];

  static int defaultShuffleSteps(ChallengeDifficulty difficulty) {
    return switch (difficulty) {
      ChallengeDifficulty.easy => 5,
      ChallengeDifficulty.medium => 11,
      ChallengeDifficulty.hard => 18,
    };
  }

  static bool isSolved(List<int> board) {
    if (board.length != solvedBoard.length) return false;
    for (var i = 0; i < solvedBoard.length; i++) {
      if (board[i] != solvedBoard[i]) return false;
    }
    return true;
  }

  /// For an odd-width (3x3) sliding puzzle, a board permutation of 0..8 is
  /// solvable if and only if its inversion count (ignoring 0) is even.
  static bool isSolvable(List<int> board) {
    if (board.length != 9) return false;
    final seen = board.toSet();
    if (seen.length != 9 || !seen.containsAll(solvedBoard)) return false;

    final tiles = board.where((v) => v != 0).toList(growable: false);
    var inversions = 0;
    for (var i = 0; i < tiles.length; i++) {
      for (var j = i + 1; j < tiles.length; j++) {
        if (tiles[i] > tiles[j]) inversions++;
      }
    }
    return inversions.isEven;
  }

  static int manhattanDistance(List<int> board) {
    var total = 0;
    for (var idx = 0; idx < board.length; idx++) {
      final value = board[idx];
      if (value == 0) continue;
      final goalIdx = value - 1;
      final row = idx ~/ gridSize;
      final col = idx % gridSize;
      final goalRow = goalIdx ~/ gridSize;
      final goalCol = goalIdx % gridSize;
      total += (row - goalRow).abs() + (col - goalCol).abs();
    }
    return total;
  }

  static List<int> neighborIndices(int emptyIndex) {
    final row = emptyIndex ~/ gridSize;
    final col = emptyIndex % gridSize;
    final neighbors = <int>[];
    if (row > 0) neighbors.add((row - 1) * gridSize + col);
    if (row < gridSize - 1) neighbors.add((row + 1) * gridSize + col);
    if (col > 0) neighbors.add(row * gridSize + (col - 1));
    if (col < gridSize - 1) neighbors.add(row * gridSize + (col + 1));
    return neighbors;
  }

  static PuzzleBoardState generateBoard(
    ChallengeDifficulty difficulty, {
    int? seed,
    Random? random,
  }) {
    final rng = random ?? (seed != null ? Random(seed) : Random());
    final shuffleSteps = defaultShuffleSteps(difficulty);
    final board = List<int>.from(solvedBoard);
    var emptyIdx = board.indexOf(0);
    var previousEmpty = -1;

    for (var step = 0; step < shuffleSteps; step++) {
      final candidates = neighborIndices(emptyIdx)
          .where((idx) => idx != previousEmpty)
          .toList(growable: false);
      final chosen = candidates[rng.nextInt(candidates.length)];
      board[emptyIdx] = board[chosen];
      board[chosen] = 0;
      previousEmpty = emptyIdx;
      emptyIdx = chosen;
    }

    if (isSolved(board)) {
      board[8] = board[7];
      board[7] = 0;
    }

    final frozen = List<int>.unmodifiable(board);
    return PuzzleBoardState(
      board: frozen,
      difficulty: difficulty,
      shuffleSteps: shuffleSteps,
      manhattanDistance: manhattanDistance(frozen),
    );
  }

  static PuzzleMoveResult trySlideTile(List<int> board, int tileIndex) {
    if (tileIndex < 0 || tileIndex >= board.length) {
      return PuzzleMoveResult(
        validMove: false,
        board: List<int>.unmodifiable(board),
        isSolved: isSolved(board),
        errorType: 'OUT_OF_BOUNDS',
      );
    }
    final emptyIdx = board.indexOf(0);
    if (tileIndex == emptyIdx) {
      return PuzzleMoveResult(
        validMove: false,
        board: List<int>.unmodifiable(board),
        isSolved: isSolved(board),
        errorType: 'EMPTY_SLOT_TAPPED',
      );
    }
    if (!neighborIndices(emptyIdx).contains(tileIndex)) {
      return PuzzleMoveResult(
        validMove: false,
        board: List<int>.unmodifiable(board),
        isSolved: isSolved(board),
        errorType: 'NON_ADJACENT_TILE',
      );
    }

    final next = List<int>.from(board);
    next[emptyIdx] = next[tileIndex];
    next[tileIndex] = 0;
    final frozen = List<int>.unmodifiable(next);
    return PuzzleMoveResult(
      validMove: true,
      board: frozen,
      isSolved: isSolved(frozen),
    );
  }
}
