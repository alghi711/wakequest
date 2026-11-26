import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';

/// Reusable Neo-Brutalist Pop difficulty selector with contextual sample preview
/// per [ChallengeType] and [ChallengeDifficulty].
class ChallengeDifficultySelector extends StatelessWidget {
  const ChallengeDifficultySelector({
    super.key,
    required this.challengeType,
    required this.selected,
    required this.onChanged,
    this.keyPrefix = 'difficulty',
  });

  final ChallengeType challengeType;
  final ChallengeDifficulty selected;
  final ValueChanged<ChallengeDifficulty> onChanged;
  final String keyPrefix;

  static String previewText(
    ChallengeType type,
    ChallengeDifficulty difficulty,
  ) {
    return switch ((type, difficulty)) {
      (ChallengeType.math, ChallengeDifficulty.easy) =>
        '2 soal penjumlahan/pengurangan ringan · contoh: 8 + 5 = ?',
      (ChallengeType.math, ChallengeDifficulty.medium) =>
        '2 soal dua digit / perkalian · contoh: 7 × 6 = ?',
      (ChallengeType.math, ChallengeDifficulty.hard) =>
        '3 soal operasi campuran · contoh: (8 × 7) + 14 = ?',
      (ChallengeType.memory, ChallengeDifficulty.easy) =>
        'Ingat 3 urutan dari 4 kotak warna & angka',
      (ChallengeType.memory, ChallengeDifficulty.medium) =>
        'Ingat 4 urutan dari 4 kotak warna & angka',
      (ChallengeType.memory, ChallengeDifficulty.hard) =>
        'Ingat 5 urutan dari 6 kotak warna & angka',
      (ChallengeType.puzzle, ChallengeDifficulty.easy) =>
        'Puzzle geser 3×3 acak ringan (5 langkah)',
      (ChallengeType.puzzle, ChallengeDifficulty.medium) =>
        'Puzzle geser 3×3 acak sedang (11 langkah)',
      (ChallengeType.puzzle, ChallengeDifficulty.hard) =>
        'Puzzle geser 3×3 acak menantang (18 langkah)',
      (ChallengeType.typing, ChallengeDifficulty.easy) =>
        'Kalimat singkat 4–5 kata (tidak peka huruf besar)',
      (ChallengeType.typing, ChallengeDifficulty.medium) =>
        'Kalimat motivasi 6–8 kata (tidak peka huruf besar)',
      (ChallengeType.typing, ChallengeDifficulty.hard) =>
        'Kalimat lengkap persis huruf besar & tanda baca',
      (ChallengeType.qr, _) => 'Memindai QR Code terdaftar secara lokal',
      (ChallengeType.photo, _) =>
        'Memfoto objek target dengan pengenalan lokal',
    };
  }

  Color _accentFor(ChallengeDifficulty difficulty) {
    return switch (difficulty) {
      ChallengeDifficulty.easy => WakeQuestColors.popLime,
      ChallengeDifficulty.medium => WakeQuestColors.popYellow,
      ChallengeDifficulty.hard => WakeQuestColors.popPink,
    };
  }

  int _barsFor(ChallengeDifficulty difficulty) {
    return switch (difficulty) {
      ChallengeDifficulty.easy => 1,
      ChallengeDifficulty.medium => 2,
      ChallengeDifficulty.hard => 3,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (var i = 0; i < ChallengeDifficulty.values.length; i++) ...[
              Expanded(
                child: _buildTierButton(ChallengeDifficulty.values[i]),
              ),
              if (i < ChallengeDifficulty.values.length - 1)
                const SizedBox(width: 6),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Container(
          key: Key('$keyPrefix-preview'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: WakeQuestColors.canvas,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: WakeQuestColors.ink, width: 1.4),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 14,
                color: WakeQuestColors.inkMuted,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  previewText(challengeType, selected),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: WakeQuestColors.inkMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTierButton(ChallengeDifficulty diff) {
    final isSelected = diff == selected;
    final activeColor = _accentFor(diff);
    final bars = _barsFor(diff);

    return GestureDetector(
      key: Key('$keyPrefix-${diff.code}'),
      onTap: () => onChanged(diff),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? activeColor : WakeQuestColors.card,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: WakeQuestColors.ink,
            width: isSelected ? 2 : 1.5,
          ),
          boxShadow: isSelected
              ? const [
                  BoxShadow(
                    color: WakeQuestColors.ink,
                    offset: Offset(2, 2),
                    blurRadius: 0,
                  ),
                ]
              : const [],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var b = 1; b <= 3; b++) ...[
                  Container(
                    width: 3,
                    height: 4.0 + b * 2.5,
                    decoration: BoxDecoration(
                      color: b <= bars
                          ? WakeQuestColors.ink
                          : WakeQuestColors.ink.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(1),
                    ),
                  ),
                  if (b < 3) const SizedBox(width: 1.5),
                ],
              ],
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                diff.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
                  color: WakeQuestColors.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
