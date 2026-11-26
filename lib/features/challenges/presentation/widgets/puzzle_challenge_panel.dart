import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';

/// Interactive 3x3 sliding-tile Puzzle Challenge generated strictly via valid
/// moves from the solved state so every board is guaranteed 100% solvable.
class PuzzleChallengePanel extends StatefulWidget {
  const PuzzleChallengePanel({
    super.key,
    required this.difficulty,
    required this.onCompleted,
    required this.onWrongAttempt,
    this.initialBoardOverride,
    this.seed,
  });

  final ChallengeDifficulty difficulty;
  final VoidCallback onCompleted;
  final ValueChanged<String> onWrongAttempt;
  final List<int>? initialBoardOverride;
  final int? seed;

  static const List<int> solvedBoard = [1, 2, 3, 4, 5, 6, 7, 8, 0];

  static bool isSolved(List<int> board) {
    if (board.length != solvedBoard.length) return false;
    for (var i = 0; i < solvedBoard.length; i++) {
      if (board[i] != solvedBoard[i]) return false;
    }
    return true;
  }

  static List<int> neighborIndices(int emptyIndex) {
    final row = emptyIndex ~/ 3;
    final col = emptyIndex % 3;
    final neighbors = <int>[];
    if (row > 0) neighbors.add((row - 1) * 3 + col);
    if (row < 2) neighbors.add((row + 1) * 3 + col);
    if (col > 0) neighbors.add(row * 3 + (col - 1));
    if (col < 2) neighbors.add(row * 3 + (col + 1));
    return neighbors;
  }

  static List<int> generateSolvableBoard(
    ChallengeDifficulty difficulty, {
    Random? random,
  }) {
    final rng = random ?? Random();
    final shuffleSteps = switch (difficulty) {
      ChallengeDifficulty.easy => 5,
      ChallengeDifficulty.medium => 11,
      ChallengeDifficulty.hard => 18,
    };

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
      // Guarantee at least one move required
      board[8] = board[7];
      board[7] = 0;
    }
    return List<int>.unmodifiable(board);
  }

  @override
  State<PuzzleChallengePanel> createState() => _PuzzleChallengePanelState();
}

class _PuzzleChallengePanelState extends State<PuzzleChallengePanel> {
  late List<int> _initialBoard;
  late List<int> _board;
  int _moves = 0;

  @override
  void initState() {
    super.initState();
    _initBoard();
  }

  @override
  void didUpdateWidget(covariant PuzzleChallengePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.difficulty != widget.difficulty ||
        oldWidget.initialBoardOverride != widget.initialBoardOverride) {
      _initBoard();
    }
  }

  void _initBoard() {
    _initialBoard = widget.initialBoardOverride != null
        ? List<int>.unmodifiable(widget.initialBoardOverride!)
        : PuzzleChallengePanel.generateSolvableBoard(
            widget.difficulty,
            random: widget.seed != null ? Random(widget.seed) : null,
          );
    _board = List<int>.from(_initialBoard);
    _moves = 0;
  }

  void _resetBoard() {
    HapticFeedback.selectionClick();
    setState(() {
      _board = List<int>.from(_initialBoard);
      _moves = 0;
    });
  }

  int get _correctTileCount {
    var count = 0;
    for (var i = 0; i < 8; i++) {
      if (_board[i] == i + 1) count++;
    }
    return count;
  }

  void _handleTileTap(int index) {
    final value = _board[index];
    if (value == 0) return;

    final emptyIdx = _board.indexOf(0);
    final legalNeighbors = PuzzleChallengePanel.neighborIndices(emptyIdx);
    if (!legalNeighbors.contains(index)) {
      HapticFeedback.heavyImpact();
      widget.onWrongAttempt(
        'Geser hanya kotak yang bersebelahan dengan ruang kosong.',
      );
      return;
    }

    HapticFeedback.selectionClick();
    setState(() {
      _board[emptyIdx] = value;
      _board[index] = 0;
      _moves++;
    });

    if (PuzzleChallengePanel.isSolved(_board)) {
      HapticFeedback.mediumImpact();
      widget.onCompleted();
    }
  }

  @override
  Widget build(BuildContext context) {
    final emptyIdx = _board.indexOf(0);
    final movableIndices =
        PuzzleChallengePanel.neighborIndices(emptyIdx).toSet();

    return Column(
      key: const Key('puzzle-challenge-panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            BrutalTag(
              key: const Key('puzzle-status-tag'),
              icon: Icons.extension_rounded,
              label: '$_correctTileCount/8 tepat · $_moves langkah',
              color: WakeQuestColors.popSky.withValues(alpha: 0.45),
            ),
            TextButton.icon(
              key: const Key('puzzle-reset-button'),
              onPressed: _resetBoard,
              icon: const Icon(Icons.restart_alt_rounded, size: 16),
              label: const Text(
                'Reset Papan',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Susun angka 1 sampai 8 secara berurutan dengan menggeser kotak ke ruang kosong:',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: WakeQuestColors.inkMuted,
          ),
        ),
        const SizedBox(height: 12),

        // 3x3 Neo-Brutalist sliding board
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 280),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: WakeQuestColors.surfaceTint,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: WakeQuestColors.ink, width: 2.2),
              ),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: 9,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                ),
                itemBuilder: (context, index) {
                  final val = _board[index];
                  if (val == 0) {
                    return Container(
                      key: const Key('puzzle-empty-slot'),
                      decoration: BoxDecoration(
                        color: WakeQuestColors.canvas,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: WakeQuestColors.ink.withValues(alpha: 0.35),
                          width: 1.5,
                        ),
                      ),
                    );
                  }

                  final isInPlace = val == index + 1;
                  final isMovable = movableIndices.contains(index);
                  final tileColor = isInPlace
                      ? WakeQuestColors.popLime
                      : (isMovable
                          ? WakeQuestColors.popYellow
                          : WakeQuestColors.card);

                  return BrutalBox(
                    key: Key('puzzle-tile-$val'),
                    color: tileColor,
                    radius: 11,
                    shadowOffset: const Offset(2.5, 2.5),
                    borderWidth: 2,
                    onTap: () => _handleTileTap(index),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$val',
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              color: WakeQuestColors.ink,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          if (isInPlace)
                            const Icon(
                              Icons.check_rounded,
                              size: 12,
                              color: WakeQuestColors.ink,
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}
