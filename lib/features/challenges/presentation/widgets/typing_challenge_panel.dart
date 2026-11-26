import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/services/challenges/typing_challenge_engine.dart';

/// Interactive Neo-Brutalist Pop Typing Challenge widget with live per-character
/// matching feedback and difficulty-based sentence pools.
class TypingChallengePanel extends StatefulWidget {
  const TypingChallengePanel({
    super.key,
    required this.difficulty,
    required this.onCompleted,
    required this.onWrongAttempt,
    this.sentenceOverride,
    this.seed,
  });

  final ChallengeDifficulty difficulty;
  final VoidCallback onCompleted;
  final ValueChanged<String> onWrongAttempt;
  final String? sentenceOverride;
  final int? seed;

  static const Map<ChallengeDifficulty, List<String>> sentenceBank =
      TypingChallengeEngine.sentenceBank;

  static String pickSentence(
    ChallengeDifficulty difficulty, {
    Random? random,
    String? exclude,
  }) {
    return TypingChallengeEngine.generatePrompt(
      difficulty,
      random: random,
      exclude: exclude,
    ).sentence;
  }

  static bool matchesTarget(
    String typed,
    String target,
    ChallengeDifficulty difficulty,
  ) {
    return TypingChallengeEngine.evaluate(
      typed: typed,
      target: target,
      difficulty: difficulty,
    ).isExactMatch;
  }

  @override
  State<TypingChallengePanel> createState() => _TypingChallengePanelState();
}

class _TypingChallengePanelState extends State<TypingChallengePanel> {
  final TextEditingController _controller = TextEditingController();
  late String _targetSentence;

  @override
  void initState() {
    super.initState();
    _initSentence();
  }

  @override
  void didUpdateWidget(covariant TypingChallengePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.difficulty != widget.difficulty ||
        oldWidget.sentenceOverride != widget.sentenceOverride) {
      _initSentence();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _initSentence() {
    _targetSentence = widget.sentenceOverride ??
        TypingChallengePanel.pickSentence(
          widget.difficulty,
          random: widget.seed != null ? Random(widget.seed) : null,
        );
    _controller.clear();
  }

  void _refreshSentence() {
    HapticFeedback.selectionClick();
    setState(() {
      _targetSentence = TypingChallengePanel.pickSentence(
        widget.difficulty,
        exclude: _targetSentence,
      );
      _controller.clear();
    });
  }

  int _matchedCharCount(String typed) {
    final hard = widget.difficulty == ChallengeDifficulty.hard;
    var count = 0;
    final maxLen = min(typed.length, _targetSentence.length);
    for (var i = 0; i < maxLen; i++) {
      final a = hard ? typed[i] : typed[i].toLowerCase();
      final b = hard ? _targetSentence[i] : _targetSentence[i].toLowerCase();
      if (a == b) {
        count++;
      } else {
        break;
      }
    }
    return count;
  }

  void _submit() {
    final typed = _controller.text;
    if (typed.trim().isEmpty) {
      widget.onWrongAttempt('Ketik kalimat target terlebih dahulu.');
      return;
    }

    if (TypingChallengePanel.matchesTarget(
      typed,
      _targetSentence,
      widget.difficulty,
    )) {
      HapticFeedback.mediumImpact();
      widget.onCompleted();
    } else {
      HapticFeedback.heavyImpact();
      widget.onWrongAttempt(
        widget.difficulty == ChallengeDifficulty.hard
            ? 'Kalimat belum persis sama (perhatikan huruf besar & tanda baca).'
            : 'Kalimat belum cocok. Periksa ejaan lalu coba lagi!',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final typed = _controller.text;
    final matched = _matchedCharCount(typed);
    final total = _targetSentence.length;
    final hasMismatch = typed.length > matched;

    return Column(
      key: const Key('typing-challenge-panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            BrutalTag(
              key: const Key('typing-progress-tag'),
              icon: Icons.keyboard_rounded,
              label: '$matched/$total karakter cocok',
              color: hasMismatch
                  ? WakeQuestColors.popPink
                  : WakeQuestColors.popLime,
            ),
            if (widget.sentenceOverride == null)
              TextButton.icon(
                key: const Key('typing-refresh-button'),
                onPressed: _refreshSentence,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text(
                  'Ganti Kalimat',
                  style: TextStyle(fontSize: 12),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),

        // Target sentence display with live character highlight
        Container(
          key: const Key('typing-target-box'),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: WakeQuestColors.canvas,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: WakeQuestColors.ink, width: 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.difficulty == ChallengeDifficulty.hard
                    ? 'Ketik persis (huruf besar & tanda baca diperhitungkan):'
                    : 'Ketik ulang kalimat berikut:',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: WakeQuestColors.inkMuted,
                ),
              ),
              const SizedBox(height: 8),
              RichText(
                key: const Key('typing-target-sentence'),
                text: TextSpan(
                  style: const TextStyle(
                    fontSize: 17,
                    height: 1.4,
                    fontWeight: FontWeight.w900,
                    color: WakeQuestColors.ink,
                  ),
                  children: [
                    if (matched > 0)
                      TextSpan(
                        text: _targetSentence.substring(0, matched),
                        style: const TextStyle(
                          backgroundColor: WakeQuestColors.popLime,
                          color: WakeQuestColors.ink,
                        ),
                      ),
                    if (hasMismatch && matched < total)
                      TextSpan(
                        text: _targetSentence.substring(matched, matched + 1),
                        style: const TextStyle(
                          backgroundColor: WakeQuestColors.popPink,
                          color: WakeQuestColors.ink,
                        ),
                      ),
                    if ((hasMismatch ? matched + 1 : matched) < total)
                      TextSpan(
                        text: _targetSentence.substring(
                          hasMismatch ? matched + 1 : matched,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        TextField(
          key: const Key('typing-input-field'),
          controller: _controller,
          enableInteractiveSelection: false,
          autocorrect: false,
          enableSuggestions: false,
          maxLines: 2,
          textInputAction: TextInputAction.done,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _submit(),
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: WakeQuestColors.ink,
          ),
          decoration: InputDecoration(
            hintText: 'Ketik kalimat di sini...',
            filled: true,
            fillColor: WakeQuestColors.card,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: WakeQuestColors.ink,
                width: 2,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: WakeQuestColors.ink,
                width: 2,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: WakeQuestColors.ink,
                width: 2.5,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 48,
          child: FilledButton.icon(
            key: const Key('typing-submit-button'),
            onPressed: _submit,
            style: FilledButton.styleFrom(
              backgroundColor: WakeQuestColors.popGreen,
              foregroundColor: WakeQuestColors.ink,
            ),
            icon: const Icon(Icons.check_rounded, size: 20),
            label: const Text(
              'Periksa Kalimat',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
            ),
          ),
        ),
      ],
    );
  }
}
