import 'dart:math';

import 'package:wakequest/core/models/alarm_challenge.dart';

enum MemoryCheckStatus {
  inProgress,
  completed,
  mismatch,
}

class MemorySequencePuzzle {
  const MemorySequencePuzzle({
    required this.sequence,
    required this.tilePoolSize,
    required this.memorizeDuration,
    required this.difficulty,
  });

  final List<int> sequence;
  final int tilePoolSize;
  final Duration memorizeDuration;
  final ChallengeDifficulty difficulty;
}

class MemoryCheckResult {
  const MemoryCheckResult({
    required this.status,
    required this.matchedCount,
    required this.totalLength,
    this.mismatchIndex,
  });

  final MemoryCheckStatus status;
  final int matchedCount;
  final int totalLength;
  final int? mismatchIndex;
}

/// Pure offline Memory Challenge sequence generator and step validator.
/// Scales sequence length, tile pool size, and memorize duration by difficulty,
/// while preventing degenerate all-same sequences.
class MemoryChallengeEngine {
  const MemoryChallengeEngine();

  static int defaultLength(ChallengeDifficulty difficulty) {
    return switch (difficulty) {
      ChallengeDifficulty.easy => 3,
      ChallengeDifficulty.medium => 4,
      ChallengeDifficulty.hard => 5,
    };
  }

  static int defaultTilePoolSize(ChallengeDifficulty difficulty) {
    return difficulty == ChallengeDifficulty.hard ? 6 : 4;
  }

  static Duration defaultMemorizeDuration(ChallengeDifficulty difficulty) {
    return switch (difficulty) {
      ChallengeDifficulty.easy => const Duration(milliseconds: 3500),
      ChallengeDifficulty.medium => const Duration(milliseconds: 3000),
      ChallengeDifficulty.hard => const Duration(milliseconds: 2500),
    };
  }

  static MemorySequencePuzzle generatePuzzle(
    ChallengeDifficulty difficulty, {
    int? lengthOverride,
    int? seed,
    Random? random,
  }) {
    final rng = random ?? (seed != null ? Random(seed) : Random());
    final poolSize = defaultTilePoolSize(difficulty);
    final length = (lengthOverride ?? defaultLength(difficulty)).clamp(2, 9);

    final seq = <int>[];
    for (var i = 0; i < length; i++) {
      var candidate = 1 + rng.nextInt(poolSize);
      // Avoid 3 consecutive identical symbols for fairness and engagement
      if (i >= 2 && seq[i - 1] == candidate && seq[i - 2] == candidate) {
        candidate = (candidate % poolSize) + 1;
      }
      seq.add(candidate);
    }

    // Guarantee at least 2 distinct tiles in every sequence
    if (seq.toSet().length < 2 && seq.length >= 2) {
      seq[seq.length - 1] = (seq.last % poolSize) + 1;
    }

    return MemorySequencePuzzle(
      sequence: List<int>.unmodifiable(seq),
      tilePoolSize: poolSize,
      memorizeDuration: defaultMemorizeDuration(difficulty),
      difficulty: difficulty,
    );
  }

  static MemoryCheckResult validateProgress(
    List<int> expected,
    List<int> entered,
  ) {
    if (entered.length > expected.length) {
      return MemoryCheckResult(
        status: MemoryCheckStatus.mismatch,
        matchedCount: 0,
        totalLength: expected.length,
        mismatchIndex: expected.length,
      );
    }
    for (var i = 0; i < entered.length; i++) {
      if (entered[i] != expected[i]) {
        return MemoryCheckResult(
          status: MemoryCheckStatus.mismatch,
          matchedCount: i,
          totalLength: expected.length,
          mismatchIndex: i,
        );
      }
    }
    if (entered.length == expected.length) {
      return MemoryCheckResult(
        status: MemoryCheckStatus.completed,
        matchedCount: expected.length,
        totalLength: expected.length,
      );
    }
    return MemoryCheckResult(
      status: MemoryCheckStatus.inProgress,
      matchedCount: entered.length,
      totalLength: expected.length,
    );
  }
}
