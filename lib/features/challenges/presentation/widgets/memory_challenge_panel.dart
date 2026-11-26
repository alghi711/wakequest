import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';

class MemoryTileSpec {
  const MemoryTileSpec({
    required this.value,
    required this.name,
    required this.color,
    required this.icon,
  });

  final int value;
  final String name;
  final Color color;
  final IconData icon;
}

/// Interactive Neo-Brutalist Pop Memory Challenge widget where the user
/// memorizes a numbered + color-coded sequence and repeats it in exact order.
class MemoryChallengePanel extends StatefulWidget {
  const MemoryChallengePanel({
    super.key,
    required this.difficulty,
    required this.onCompleted,
    required this.onWrongAttempt,
    this.sequenceOverride,
    this.autoHide = true,
    this.memorizeDuration = const Duration(seconds: 3),
    this.seed,
  });

  final ChallengeDifficulty difficulty;
  final VoidCallback onCompleted;
  final ValueChanged<String> onWrongAttempt;
  final List<int>? sequenceOverride;
  final bool autoHide;
  final Duration memorizeDuration;
  final int? seed;

  static const List<MemoryTileSpec> allTiles = [
    MemoryTileSpec(
      value: 1,
      name: 'Kuning',
      color: WakeQuestColors.popYellow,
      icon: Icons.wb_sunny_rounded,
    ),
    MemoryTileSpec(
      value: 2,
      name: 'Hijau',
      color: WakeQuestColors.popGreen,
      icon: Icons.eco_rounded,
    ),
    MemoryTileSpec(
      value: 3,
      name: 'Biru',
      color: WakeQuestColors.popSky,
      icon: Icons.water_drop_rounded,
    ),
    MemoryTileSpec(
      value: 4,
      name: 'Pink',
      color: WakeQuestColors.popPink,
      icon: Icons.favorite_rounded,
    ),
    MemoryTileSpec(
      value: 5,
      name: 'Ungu',
      color: WakeQuestColors.popPurple,
      icon: Icons.auto_awesome_rounded,
    ),
    MemoryTileSpec(
      value: 6,
      name: 'Lime',
      color: WakeQuestColors.popLime,
      icon: Icons.bolt_rounded,
    ),
  ];

  static List<int> generateSequence(
    ChallengeDifficulty difficulty, {
    Random? random,
  }) {
    final rng = random ?? Random();
    final tileCount = difficulty == ChallengeDifficulty.hard ? 6 : 4;
    final length = switch (difficulty) {
      ChallengeDifficulty.easy => 3,
      ChallengeDifficulty.medium => 4,
      ChallengeDifficulty.hard => 5,
    };
    return List<int>.generate(length, (_) => 1 + rng.nextInt(tileCount));
  }

  @override
  State<MemoryChallengePanel> createState() => _MemoryChallengePanelState();
}

class _MemoryChallengePanelState extends State<MemoryChallengePanel> {
  late List<int> _sequence;
  final List<int> _entered = <int>[];
  bool _isMemorizing = true;
  Timer? _hideTimer;

  List<MemoryTileSpec> get _activeTiles {
    final maxVal = _sequence.fold<int>(4, (m, v) => v > m ? v : m);
    final count = widget.difficulty == ChallengeDifficulty.hard || maxVal > 4
        ? 6
        : 4;
    return MemoryChallengePanel.allTiles.take(count).toList(growable: false);
  }

  MemoryTileSpec _specFor(int value) {
    return MemoryChallengePanel.allTiles.firstWhere(
      (t) => t.value == value,
      orElse: () => MemoryChallengePanel.allTiles.first,
    );
  }

  @override
  void initState() {
    super.initState();
    _initSequence();
  }

  @override
  void didUpdateWidget(covariant MemoryChallengePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.difficulty != widget.difficulty ||
        oldWidget.sequenceOverride != widget.sequenceOverride) {
      _initSequence();
    }
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  void _initSequence() {
    _hideTimer?.cancel();
    _sequence = widget.sequenceOverride ??
        MemoryChallengePanel.generateSequence(
          widget.difficulty,
          random: widget.seed != null ? Random(widget.seed) : null,
        );
    _entered.clear();
    _isMemorizing = true;
    _scheduleAutoHide();
  }

  void _scheduleAutoHide() {
    _hideTimer?.cancel();
    if (widget.autoHide) {
      _hideTimer = Timer(widget.memorizeDuration, () {
        if (mounted && _isMemorizing) {
          setState(() => _isMemorizing = false);
        }
      });
    }
  }

  void _startRecall() {
    _hideTimer?.cancel();
    HapticFeedback.selectionClick();
    setState(() {
      _isMemorizing = false;
      _entered.clear();
    });
  }

  void _replaySequence() {
    HapticFeedback.selectionClick();
    setState(() {
      _isMemorizing = true;
      _entered.clear();
    });
    _scheduleAutoHide();
  }

  void _handleTileTap(int value) {
    if (_isMemorizing) return;
    HapticFeedback.selectionClick();

    final expectedIndex = _entered.length;
    if (expectedIndex >= _sequence.length) return;

    if (_sequence[expectedIndex] == value) {
      setState(() => _entered.add(value));
      if (_entered.length == _sequence.length) {
        HapticFeedback.mediumImpact();
        widget.onCompleted();
      }
    } else {
      HapticFeedback.heavyImpact();
      setState(() => _entered.clear());
      widget.onWrongAttempt(
        'Urutan ke-${expectedIndex + 1} belum tepat. Ulangi dari awal atau ketuk Lihat Ulang!',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tiles = _activeTiles;

    return Column(
      key: const Key('memory-challenge-panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            BrutalTag(
              key: const Key('memory-phase-tag'),
              icon: _isMemorizing
                  ? Icons.visibility_rounded
                  : Icons.touch_app_rounded,
              label: _isMemorizing
                  ? 'Hafalkan Urutan (${_sequence.length})'
                  : 'Ulangi Urutan (${_entered.length}/${_sequence.length})',
              color: _isMemorizing
                  ? WakeQuestColors.popPurple
                  : WakeQuestColors.popLime,
            ),
            if (!_isMemorizing)
              TextButton.icon(
                key: const Key('memory-replay-button'),
                onPressed: _replaySequence,
                icon: const Icon(Icons.replay_rounded, size: 16),
                label: const Text(
                  'Lihat Ulang',
                  style: TextStyle(fontSize: 12),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),

        // Sequence display / progress strip
        Container(
          key: const Key('memory-sequence-box'),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: WakeQuestColors.canvas,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: WakeQuestColors.ink, width: 2),
          ),
          child: Column(
            children: [
              Text(
                _isMemorizing
                    ? 'Ingat urutan angka & warna berikut:'
                    : 'Ketuk kotak sesuai urutan yang kamu ingat:',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: WakeQuestColors.inkMuted,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (var i = 0; i < _sequence.length; i++)
                    _buildSequenceSlot(i),
                ],
              ),
              if (_isMemorizing) ...[
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: FilledButton.icon(
                    key: const Key('memory-ready-button'),
                    onPressed: _startRecall,
                    style: FilledButton.styleFrom(
                      backgroundColor: WakeQuestColors.popYellow,
                      foregroundColor: WakeQuestColors.ink,
                    ),
                    icon: const Icon(Icons.play_arrow_rounded, size: 20),
                    label: const Text(
                      'Sudah Hafal! Mulai Ulangi',
                      style: TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Interactive color+number tile grid
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: tiles.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: tiles.length > 4 ? 3 : 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: tiles.length > 4 ? 1.25 : 2.1,
          ),
          itemBuilder: (context, index) {
            final tile = tiles[index];
            return Opacity(
              opacity: _isMemorizing ? 0.55 : 1.0,
              child: BrutalBox(
                key: Key('memory-tile-${tile.value}'),
                color: tile.color,
                radius: 13,
                shadowOffset: const Offset(3, 3),
                onTap: _isMemorizing ? null : () => _handleTileTap(tile.value),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(tile.icon, size: 19, color: WakeQuestColors.ink),
                    const SizedBox(width: 6),
                    Text(
                      '${tile.value}',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: WakeQuestColors.ink,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        tile.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: WakeQuestColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildSequenceSlot(int index) {
    final revealed = _isMemorizing || index < _entered.length;
    final value = _sequence[index];
    final spec = _specFor(value);

    return Container(
      key: Key('memory-slot-$index'),
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: revealed ? spec.color : WakeQuestColors.card,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: WakeQuestColors.ink, width: 2),
      ),
      child: Text(
        revealed ? '$value' : '?',
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w900,
          color: revealed ? WakeQuestColors.ink : WakeQuestColors.inkMuted,
        ),
      ),
    );
  }
}
