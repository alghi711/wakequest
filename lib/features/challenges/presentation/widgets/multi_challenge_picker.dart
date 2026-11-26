import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';

enum ChallengePickerCategory {
  all('ALL', 'Semua'),
  cognitive('COGNITIVE', 'Kognitif'),
  physical('PHYSICAL', 'Aksi Fisik');

  const ChallengePickerCategory(this.code, this.label);
  final String code;
  final String label;
}

class ChallengeCombinationPreset {
  const ChallengeCombinationPreset({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.challenges,
  });

  final String id;
  final String title;
  final String subtitle;
  final Color accent;
  final List<AlarmChallengeConfig> challenges;

  static const List<ChallengeCombinationPreset> mockPresets = [
    ChallengeCombinationPreset(
      id: 'quick',
      title: 'Bangun Cepat',
      subtitle: 'Math + Typing',
      accent: WakeQuestColors.popYellow,
      challenges: [
        AlarmChallengeConfig(
          id: 901,
          type: ChallengeType.math,
          difficulty: ChallengeDifficulty.easy,
          sequenceOrder: 1,
        ),
        AlarmChallengeConfig(
          id: 902,
          type: ChallengeType.typing,
          difficulty: ChallengeDifficulty.easy,
          sequenceOrder: 2,
        ),
      ],
    ),
    ChallengeCombinationPreset(
      id: 'focus',
      title: 'Fokus Penuh',
      subtitle: 'Math + Memory + Puzzle',
      accent: WakeQuestColors.popPurple,
      challenges: [
        AlarmChallengeConfig(
          id: 903,
          type: ChallengeType.math,
          difficulty: ChallengeDifficulty.medium,
          sequenceOrder: 1,
        ),
        AlarmChallengeConfig(
          id: 904,
          type: ChallengeType.memory,
          difficulty: ChallengeDifficulty.medium,
          sequenceOrder: 2,
        ),
        AlarmChallengeConfig(
          id: 905,
          type: ChallengeType.puzzle,
          difficulty: ChallengeDifficulty.easy,
          sequenceOrder: 3,
        ),
      ],
    ),
    ChallengeCombinationPreset(
      id: 'physical',
      title: 'Bangun Dari Kasur',
      subtitle: 'Math + QR Scan',
      accent: WakeQuestColors.popGreen,
      challenges: [
        AlarmChallengeConfig(
          id: 906,
          type: ChallengeType.math,
          difficulty: ChallengeDifficulty.easy,
          sequenceOrder: 1,
        ),
        AlarmChallengeConfig(
          id: 907,
          type: ChallengeType.qr,
          difficulty: ChallengeDifficulty.medium,
          sequenceOrder: 2,
        ),
      ],
    ),
  ];
}

/// Interactive Neo-Brutalist Pop multi-challenge picker supporting category
/// filtering, quick mock presets, per-type counters, and max-limit enforcement.
class MultiChallengePicker extends StatefulWidget {
  const MultiChallengePicker({
    super.key,
    required this.selectedChallenges,
    required this.maxSteps,
    required this.onAddType,
    required this.onApplyPreset,
    this.onRemoveLastOfType,
  });

  final List<AlarmChallengeConfig> selectedChallenges;
  final int maxSteps;
  final ValueChanged<ChallengeType> onAddType;
  final ValueChanged<ChallengeCombinationPreset> onApplyPreset;
  final ValueChanged<ChallengeType>? onRemoveLastOfType;

  @override
  State<MultiChallengePicker> createState() => _MultiChallengePickerState();
}

class _MultiChallengePickerState extends State<MultiChallengePicker> {
  ChallengePickerCategory _category = ChallengePickerCategory.all;

  bool _matchesCategory(ChallengeType type) {
    switch (_category) {
      case ChallengePickerCategory.all:
        return true;
      case ChallengePickerCategory.cognitive:
        return type == ChallengeType.math ||
            type == ChallengeType.memory ||
            type == ChallengeType.puzzle ||
            type == ChallengeType.typing;
      case ChallengePickerCategory.physical:
        return type == ChallengeType.qr || type == ChallengeType.photo;
    }
  }

  Color _accentFor(ChallengeType type) {
    return switch (type) {
      ChallengeType.math => WakeQuestColors.popYellow,
      ChallengeType.memory => WakeQuestColors.popPurple,
      ChallengeType.puzzle => WakeQuestColors.popSky,
      ChallengeType.typing => WakeQuestColors.popLime,
      ChallengeType.qr => WakeQuestColors.popGreen,
      ChallengeType.photo => WakeQuestColors.popPeach,
    };
  }

  @override
  Widget build(BuildContext context) {
    final isAtLimit = widget.selectedChallenges.length >= widget.maxSteps;
    final filteredTypes = ChallengeType.values
        .where(_matchesCategory)
        .toList(growable: false);

    return Column(
      key: const Key('multi-challenge-picker'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Mock combo presets row
        const Text(
          'Paket Gabungan Cepat',
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w900,
            color: WakeQuestColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final preset in ChallengeCombinationPreset.mockPresets)
              BrutalBox(
                key: Key('combo-preset-${preset.id}'),
                color: preset.accent.withValues(alpha: 0.35),
                radius: 12,
                shadowOffset: const Offset(2.5, 2.5),
                borderWidth: 1.8,
                onTap: () => widget.onApplyPreset(preset),
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      preset.title,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: WakeQuestColors.ink,
                      ),
                    ),
                    Text(
                      preset.subtitle,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: WakeQuestColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),

        // Category filter pills
        Row(
          children: [
            const Expanded(
              child: Text(
                'Pilih Tantangan Manual',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: WakeQuestColors.ink,
                ),
              ),
            ),
            BrutalTag(
              label: '${widget.selectedChallenges.length}/${widget.maxSteps}',
              color: isAtLimit
                  ? WakeQuestColors.popPink
                  : WakeQuestColors.popLime,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final cat in ChallengePickerCategory.values)
              ChoiceChip(
                key: Key('picker-filter-${cat.code}'),
                label: Text(cat.label),
                selected: _category == cat,
                onSelected: (_) => setState(() => _category = cat),
              ),
          ],
        ),
        const SizedBox(height: 10),

        // Multi-select challenge cards
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final type in filteredTypes)
              _buildTypeTile(type, isAtLimit: isAtLimit),
          ],
        ),
      ],
    );
  }

  Widget _buildTypeTile(ChallengeType type, {required bool isAtLimit}) {
    final count = widget.selectedChallenges.where((c) => c.type == type).length;
    final accent = _accentFor(type);

    return BrutalBox(
      color: count > 0 ? accent.withValues(alpha: 0.25) : WakeQuestColors.card,
      radius: 13,
      shadowOffset: const Offset(2.5, 2.5),
      borderWidth: 1.8,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          BrutalIconSquare(
            icon: type.icon,
            color: accent,
            size: 32,
            iconSize: 17,
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                type.label,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                  color: WakeQuestColors.ink,
                ),
              ),
              Text(
                count > 0 ? 'Terpilih ${count}x' : 'Belum dipilih',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: WakeQuestColors.inkMuted,
                ),
              ),
            ],
          ),
          const SizedBox(width: 8),
          if (count > 0 && widget.onRemoveLastOfType != null) ...[
            InkWell(
              key: Key('combo-dec-${type.code}'),
              onTap: () => widget.onRemoveLastOfType!(type),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: WakeQuestColors.card,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: WakeQuestColors.ink, width: 1.5),
                ),
                child: const Icon(
                  Icons.remove_rounded,
                  size: 16,
                  color: WakeQuestColors.ink,
                ),
              ),
            ),
            const SizedBox(width: 5),
          ],
          InkWell(
            key: Key('combo-add-${type.code}'),
            onTap: () => widget.onAddType(type),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isAtLimit
                    ? WakeQuestColors.surfaceTint
                    : WakeQuestColors.popYellow,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: WakeQuestColors.ink, width: 1.5),
              ),
              child: Icon(
                Icons.add_rounded,
                size: 16,
                color: isAtLimit
                    ? WakeQuestColors.inkMuted
                    : WakeQuestColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
