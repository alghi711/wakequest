import 'dart:math';

import 'package:wakequest/core/models/alarm_challenge.dart';

class TypingPrompt {
  const TypingPrompt({
    required this.sentence,
    required this.difficulty,
    required this.caseSensitive,
  });

  final String sentence;
  final ChallengeDifficulty difficulty;
  final bool caseSensitive;
}

class TypingEvaluation {
  const TypingEvaluation({
    required this.isExactMatch,
    required this.matchedPrefixLength,
    required this.targetLength,
    required this.accuracyPercent,
    this.firstMismatchIndex,
    this.errorType,
  });

  final bool isExactMatch;
  final int matchedPrefixLength;
  final int targetLength;
  final int accuracyPercent;
  final int? firstMismatchIndex;
  final String? errorType;
}

/// Pure offline Typing Challenge sentence generator and evaluator.
class TypingChallengeEngine {
  const TypingChallengeEngine();

  static const Map<ChallengeDifficulty, List<String>> sentenceBank = {
    ChallengeDifficulty.easy: [
      'Pagi ini aku bangun segar',
      'Hari baru semangat baru',
      'Mulai hari dengan senyum',
      'Bangun pagi raih mimpi',
      'Minum air dan mulai gerak',
      'Pagi cerah hati tenang',
    ],
    ChallengeDifficulty.medium: [
      'Langkah kecil pagi ini membawa hasil besar',
      'Fokus pada tujuan dan jangan tunda lagi',
      'Disiplin pagi hari membentuk kebiasaan hebat',
      'Setiap pagi adalah kesempatan baru berkarya',
      'Tubuh bugar dan pikiran jernih siap beraksi',
    ],
    ChallengeDifficulty.hard: [
      'Bangun tepat waktu, minum air putih, lalu mulai aktivitas!',
      'Konsistensi 1% setiap pagi mengalahkan rencana tanpa aksi.',
      'Kendalikan pagimu sekarang, maka kamu kendalikan harimu!',
      'Target hari ini: 100% fokus, nol alasan, dan eksekusi nyata.',
    ],
  };

  static TypingPrompt generatePrompt(
    ChallengeDifficulty difficulty, {
    int? seed,
    Random? random,
    String? exclude,
    String? customSentence,
  }) {
    final caseSensitive = difficulty == ChallengeDifficulty.hard;
    if (customSentence != null && customSentence.trim().isNotEmpty) {
      return TypingPrompt(
        sentence: customSentence.trim(),
        difficulty: difficulty,
        caseSensitive: caseSensitive,
      );
    }

    final pool =
        sentenceBank[difficulty] ?? sentenceBank[ChallengeDifficulty.easy]!;
    final candidates = exclude == null
        ? pool
        : pool.where((s) => s != exclude).toList(growable: false);
    final effective = candidates.isEmpty ? pool : candidates;
    final rng = random ?? (seed != null ? Random(seed) : Random());
    return TypingPrompt(
      sentence: effective[rng.nextInt(effective.length)],
      difficulty: difficulty,
      caseSensitive: caseSensitive,
    );
  }

  static String normalize(String text, {required bool caseSensitive}) {
    final collapsed = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    return caseSensitive ? collapsed : collapsed.toLowerCase();
  }

  static TypingEvaluation evaluate({
    required String typed,
    required String target,
    required ChallengeDifficulty difficulty,
    bool? caseSensitiveOverride,
  }) {
    final caseSensitive =
        caseSensitiveOverride ?? (difficulty == ChallengeDifficulty.hard);
    final normTyped = normalize(typed, caseSensitive: caseSensitive);
    final normTarget = normalize(target, caseSensitive: caseSensitive);

    if (normTyped.isEmpty) {
      return TypingEvaluation(
        isExactMatch: false,
        matchedPrefixLength: 0,
        targetLength: normTarget.length,
        accuracyPercent: 0,
        firstMismatchIndex: 0,
        errorType: 'EMPTY_INPUT',
      );
    }

    final minLen = min(normTyped.length, normTarget.length);
    var prefixMatch = 0;
    int? firstMismatch;
    var matchingChars = 0;

    for (var i = 0; i < minLen; i++) {
      if (normTyped[i] == normTarget[i]) {
        matchingChars++;
        if (firstMismatch == null) {
          prefixMatch++;
        }
      } else {
        firstMismatch ??= i;
      }
    }

    if (firstMismatch == null && normTyped.length != normTarget.length) {
      firstMismatch = minLen;
    }

    final exact = normTyped == normTarget;
    final denom = max(normTarget.length, normTyped.length);
    final accuracy = denom == 0 ? 100 : ((matchingChars * 100) / denom).round();

    String? errorType;
    if (!exact) {
      if (normTyped.length < normTarget.length &&
          normTarget.startsWith(normTyped)) {
        errorType = 'INCOMPLETE_TEXT';
      } else if (caseSensitive &&
          normTyped.toLowerCase() == normTarget.toLowerCase()) {
        errorType = 'CASE_MISMATCH';
      } else {
        errorType = 'TEXT_MISMATCH';
      }
    }

    return TypingEvaluation(
      isExactMatch: exact,
      matchedPrefixLength: prefixMatch,
      targetLength: normTarget.length,
      accuracyPercent: accuracy.clamp(0, 100),
      firstMismatchIndex: exact ? null : firstMismatch,
      errorType: errorType,
    );
  }
}
