import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';

class MathProblem {
  const MathProblem({
    required this.expression,
    required this.answer,
  });

  final String expression;
  final int answer;

  static List<MathProblem> generateSet(
    ChallengeDifficulty difficulty, {
    int? count,
    Random? random,
  }) {
    final rng = random ?? Random();
    final total = count ??
        switch (difficulty) {
          ChallengeDifficulty.easy => 2,
          ChallengeDifficulty.medium => 2,
          ChallengeDifficulty.hard => 3,
        };

    return List<MathProblem>.generate(total, (_) {
      return switch (difficulty) {
        ChallengeDifficulty.easy => _generateEasy(rng),
        ChallengeDifficulty.medium => _generateMedium(rng),
        ChallengeDifficulty.hard => _generateHard(rng),
      };
    });
  }

  static MathProblem _generateEasy(Random rng) {
    final a = 3 + rng.nextInt(12);
    final b = 2 + rng.nextInt(10);
    if (rng.nextBool()) {
      return MathProblem(expression: '$a + $b', answer: a + b);
    }
    final high = max(a, b);
    final low = min(a, b);
    return MathProblem(expression: '$high - $low', answer: high - low);
  }

  static MathProblem _generateMedium(Random rng) {
    final mode = rng.nextInt(3);
    if (mode == 0) {
      final a = 14 + rng.nextInt(35);
      final b = 11 + rng.nextInt(28);
      return MathProblem(expression: '$a + $b', answer: a + b);
    } else if (mode == 1) {
      final a = 35 + rng.nextInt(50);
      final b = 12 + rng.nextInt(25);
      return MathProblem(expression: '$a - $b', answer: a - b);
    } else {
      final a = 4 + rng.nextInt(8);
      final b = 3 + rng.nextInt(8);
      return MathProblem(expression: '$a × $b', answer: a * b);
    }
  }

  static MathProblem _generateHard(Random rng) {
    final a = 6 + rng.nextInt(9);
    final b = 4 + rng.nextInt(8);
    final c = 7 + rng.nextInt(22);
    if (rng.nextBool()) {
      return MathProblem(expression: '($a × $b) + $c', answer: a * b + c);
    }
    final product = a * b;
    final sub = min(c, product - 1);
    return MathProblem(expression: '($a × $b) - $sub', answer: product - sub);
  }
}

/// Interactive Neo-Brutalist Pop Math Challenge widget with custom high-contrast
/// numeric keypad optimized for half-asleep interaction.
class MathChallengePanel extends StatefulWidget {
  const MathChallengePanel({
    super.key,
    required this.difficulty,
    required this.onCompleted,
    required this.onWrongAttempt,
    this.problemsOverride,
    this.seed,
  });

  final ChallengeDifficulty difficulty;
  final VoidCallback onCompleted;
  final ValueChanged<String> onWrongAttempt;
  final List<MathProblem>? problemsOverride;
  final int? seed;

  @override
  State<MathChallengePanel> createState() => _MathChallengePanelState();
}

class _MathChallengePanelState extends State<MathChallengePanel> {
  late List<MathProblem> _problems;
  int _questionIndex = 0;
  String _input = '';

  @override
  void initState() {
    super.initState();
    _initProblems();
  }

  @override
  void didUpdateWidget(covariant MathChallengePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.difficulty != widget.difficulty ||
        oldWidget.problemsOverride != widget.problemsOverride) {
      _initProblems();
    }
  }

  void _initProblems() {
    _problems = widget.problemsOverride ??
        MathProblem.generateSet(
          widget.difficulty,
          random: widget.seed != null ? Random(widget.seed) : null,
        );
    _questionIndex = 0;
    _input = '';
  }

  MathProblem get _current => _problems[_questionIndex];

  void _appendDigit(String digit) {
    if (_input.length >= 5) return;
    HapticFeedback.selectionClick();
    setState(() => _input += digit);
  }

  void _backspace() {
    if (_input.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() => _input = _input.substring(0, _input.length - 1));
  }

  void _clear() {
    if (_input.isEmpty) return;
    setState(() => _input = '');
  }

  void _submit() {
    final parsed = int.tryParse(_input.trim());
    if (parsed == null) {
      widget.onWrongAttempt('Masukkan angka jawaban terlebih dahulu.');
      return;
    }

    if (parsed == _current.answer) {
      HapticFeedback.mediumImpact();
      if (_questionIndex + 1 >= _problems.length) {
        setState(() => _input = '');
        widget.onCompleted();
      } else {
        setState(() {
          _questionIndex++;
          _input = '';
        });
      }
    } else {
      HapticFeedback.heavyImpact();
      setState(() => _input = '');
      widget.onWrongAttempt(
        'Jawaban $parsed belum tepat untuk ${_current.expression}. Coba lagi!',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('math-challenge-panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            BrutalTag(
              key: const Key('math-question-progress'),
              icon: Icons.calculate_rounded,
              label: 'Soal ${_questionIndex + 1} dari ${_problems.length}',
              color: WakeQuestColors.popYellow,
            ),
            Text(
              'Ketuk angka di bawah',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: WakeQuestColors.inkMuted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Equation hero box
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          decoration: BoxDecoration(
            color: WakeQuestColors.canvas,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: WakeQuestColors.ink, width: 2),
          ),
          child: Column(
            children: [
              Text(
                '${_current.expression} = ?',
                key: const Key('math-problem-expression'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.6,
                  color: WakeQuestColors.ink,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: WakeQuestColors.card,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: WakeQuestColors.ink, width: 1.8),
                ),
                child: Text(
                  _input.isEmpty ? 'Ketik jawaban...' : _input,
                  key: const Key('math-answer-display'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: _input.isEmpty
                        ? WakeQuestColors.inkMuted
                        : WakeQuestColors.ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Custom Neo-Brutalist 3x4 keypad
        _buildKeypadRow(['1', '2', '3']),
        const SizedBox(height: 8),
        _buildKeypadRow(['4', '5', '6']),
        const SizedBox(height: 8),
        _buildKeypadRow(['7', '8', '9']),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _KeypadActionTile(
                key: const Key('math-key-clear'),
                label: 'C',
                color: WakeQuestColors.surfaceTint,
                onTap: _clear,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _KeypadActionTile(
                key: const Key('math-key-0'),
                label: '0',
                color: WakeQuestColors.card,
                onTap: () => _appendDigit('0'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _KeypadActionTile(
                key: const Key('math-key-backspace'),
                icon: Icons.backspace_outlined,
                color: WakeQuestColors.popPeach,
                onTap: _backspace,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 48,
          child: FilledButton.icon(
            key: const Key('math-submit-button'),
            onPressed: _submit,
            style: FilledButton.styleFrom(
              backgroundColor: WakeQuestColors.popGreen,
              foregroundColor: WakeQuestColors.ink,
            ),
            icon: const Icon(Icons.check_rounded, size: 20),
            label: const Text(
              'Periksa Jawaban',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildKeypadRow(List<String> digits) {
    return Row(
      children: [
        for (var i = 0; i < digits.length; i++) ...[
          Expanded(
            child: _KeypadActionTile(
              key: Key('math-key-${digits[i]}'),
              label: digits[i],
              color: WakeQuestColors.card,
              onTap: () => _appendDigit(digits[i]),
            ),
          ),
          if (i < digits.length - 1) const SizedBox(width: 8),
        ],
      ],
    );
  }
}

class _KeypadActionTile extends StatelessWidget {
  const _KeypadActionTile({
    super.key,
    this.label,
    this.icon,
    required this.color,
    required this.onTap,
  });

  final String? label;
  final IconData? icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return BrutalBox(
      color: color,
      radius: 11,
      shadowOffset: const Offset(2, 2),
      borderWidth: 1.8,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: icon != null
            ? Icon(icon, size: 20, color: WakeQuestColors.ink)
            : Text(
                label ?? '',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: WakeQuestColors.ink,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
      ),
    );
  }
}
