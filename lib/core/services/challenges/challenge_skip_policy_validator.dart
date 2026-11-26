import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/features/challenges/models/challenge_run_state.dart';

class CombinationValidationReport {
  const CombinationValidationReport({
    required this.isValid,
    required this.errors,
    required this.warnings,
    required this.requiredCount,
    required this.optionalCount,
  });

  final bool isValid;
  final List<String> errors;
  final List<String> warnings;
  final int requiredCount;
  final int optionalCount;
}

class SkipDecision {
  const SkipDecision({
    required this.allowed,
    required this.reasonCode,
    required this.message,
    required this.remainingRequiredCount,
  });

  final bool allowed;
  final String reasonCode;
  final String message;
  final int remainingRequiredCount;
}

class ChainCompletionEvaluation {
  const ChainCompletionEvaluation({
    required this.canDismissAlarm,
    required this.completedRequiredCount,
    required this.totalRequiredCount,
    required this.skippedOptionalCount,
    required this.pendingRequiredIndices,
  });

  final bool canDismissAlarm;
  final int completedRequiredCount;
  final int totalRequiredCount;
  final int skippedOptionalCount;
  final List<int> pendingRequiredIndices;
}

/// Enforces configuration-time and runtime rules for required vs optional
/// challenges and the Skip action across multi-challenge combinations.
class ChallengeSkipPolicyValidator {
  const ChallengeSkipPolicyValidator();

  static const int maxChallengesPerAlarm = 5;

  static CombinationValidationReport validateCombination(
    List<AlarmChallengeConfig> challenges,
  ) {
    final errors = <String>[];
    final warnings = <String>[];

    final requiredCount = challenges.where((c) => c.isRequired).length;
    final optionalCount = challenges.length - requiredCount;

    if (challenges.length > maxChallengesPerAlarm) {
      errors.add(
        'Maksimal $maxChallengesPerAlarm tantangan per alarm agar tetap praktis saat bangun tidur.',
      );
    }

    if (challenges.isNotEmpty && requiredCount == 0) {
      errors.add(
        'Minimal 1 tantangan harus berstatus Wajib agar kombinasi tidak bisa dilewati seluruhnya.',
      );
    }

    final seenOrders = <int>{};
    for (final c in challenges) {
      if (c.sequenceOrder < 1) {
        errors.add('Urutan tantangan (sequenceOrder) harus >= 1.');
        break;
      }
      if (!seenOrders.add(c.sequenceOrder)) {
        warnings.add(
          'Terdapat nomor urutan duplikat; sistem akan menormalisasi urutan secara otomatis saat disimpan.',
        );
        break;
      }
    }

    if (challenges.length >= 4) {
      warnings.add(
        'Kombinasi ${challenges.length} tantangan cukup panjang. Pastikan Hentikan Darurat tetap mudah diingat.',
      );
    }

    return CombinationValidationReport(
      isValid: errors.isEmpty,
      errors: List<String>.unmodifiable(errors),
      warnings: List<String>.unmodifiable(warnings),
      requiredCount: requiredCount,
      optionalCount: optionalCount,
    );
  }

  /// Ensures a non-empty challenge list has contiguous `1..n` sequence orders
  /// and at least one required challenge (promoting the first step if all were optional).
  static List<AlarmChallengeConfig> normalizeForSave(
    List<AlarmChallengeConfig> challenges,
  ) {
    if (challenges.isEmpty) return const <AlarmChallengeConfig>[];
    final bounded = challenges.take(maxChallengesPerAlarm).toList();
    final hasRequired = bounded.any((c) => c.isRequired);

    return List<AlarmChallengeConfig>.generate(bounded.length, (i) {
      final item = bounded[i];
      return item.copyWith(
        sequenceOrder: i + 1,
        isRequired: (!hasRequired && i == 0) ? true : item.isRequired,
      );
    }, growable: false);
  }

  static SkipDecision evaluateSkipRequest(
    ChallengeRunSession session,
    int stepIndex,
  ) {
    final remainingReq = _countRemainingRequired(session);

    if (stepIndex < 0 || stepIndex >= session.challenges.length) {
      return SkipDecision(
        allowed: false,
        reasonCode: 'INVALID_STEP_INDEX',
        message: 'Langkah tantangan tidak valid.',
        remainingRequiredCount: remainingReq,
      );
    }

    if (session.completedSteps.contains(stepIndex) ||
        session.skippedSteps.contains(stepIndex)) {
      return SkipDecision(
        allowed: false,
        reasonCode: 'STEP_ALREADY_RESOLVED',
        message: 'Tantangan ini sudah diselesaikan atau dilewati.',
        remainingRequiredCount: remainingReq,
      );
    }

    final challenge = session.challenges[stepIndex];
    if (challenge.isRequired) {
      return SkipDecision(
        allowed: false,
        reasonCode: 'REQUIRED_STEP_LOCKED',
        message:
            '${challenge.type.title} berstatus Wajib dan tidak dapat dilewati. Selesaikan atau gunakan Hentikan Darurat.',
        remainingRequiredCount: remainingReq,
      );
    }

    return SkipDecision(
      allowed: true,
      reasonCode: 'OPTIONAL_SKIP_ALLOWED',
      message: '${challenge.type.title} bersifat Opsional dan dapat dilewati.',
      remainingRequiredCount: remainingReq,
    );
  }

  static ChainCompletionEvaluation evaluateChainCompletion(
    ChallengeRunSession session,
  ) {
    final pendingRequired = <int>[];
    var totalRequired = 0;
    var completedRequired = 0;
    var skippedOptional = 0;

    for (var i = 0; i < session.challenges.length; i++) {
      final item = session.challenges[i];
      if (item.isRequired) {
        totalRequired++;
        if (session.completedSteps.contains(i) &&
            !session.skippedSteps.contains(i)) {
          completedRequired++;
        } else {
          pendingRequired.add(i);
        }
      } else if (session.skippedSteps.contains(i)) {
        skippedOptional++;
      }
    }

    final canDismiss = pendingRequired.isEmpty && session.allCompleted;
    return ChainCompletionEvaluation(
      canDismissAlarm: canDismiss,
      completedRequiredCount: completedRequired,
      totalRequiredCount: totalRequired,
      skippedOptionalCount: skippedOptional,
      pendingRequiredIndices: List<int>.unmodifiable(pendingRequired),
    );
  }

  static int _countRemainingRequired(ChallengeRunSession session) {
    var count = 0;
    for (var i = 0; i < session.challenges.length; i++) {
      if (session.challenges[i].isRequired &&
          !session.completedSteps.contains(i)) {
        count++;
      }
    }
    return count;
  }
}
