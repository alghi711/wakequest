import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/features/challenges/models/challenge_run_state.dart';
import 'package:wakequest/features/challenges/presentation/challenge_runner_page.dart';

/// Dedicated screen for browsing all WakeQuest challenge types, building a
/// multi-challenge sequence, tuning difficulty per item, and test-running it.
class ChallengeConfigPage extends StatefulWidget {
  const ChallengeConfigPage({
    super.key,
    this.initialChallenges = const <AlarmChallengeConfig>[],
    this.alarmLabel = 'Alarm',
    this.maxChallenges = 4,
  });

  final List<AlarmChallengeConfig> initialChallenges;
  final String alarmLabel;
  final int maxChallenges;

  @override
  State<ChallengeConfigPage> createState() => _ChallengeConfigPageState();
}

class _ChallengeConfigPageState extends State<ChallengeConfigPage> {
  late List<AlarmChallengeConfig> _selected;
  int _nextId = 100;

  @override
  void initState() {
    super.initState();
    _selected = List<AlarmChallengeConfig>.from(widget.initialChallenges)
      ..sort((a, b) => a.sequenceOrder.compareTo(b.sequenceOrder));
    for (final item in _selected) {
      if (item.id >= _nextId) _nextId = item.id + 1;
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

  List<AlarmChallengeConfig> _reindexed(List<AlarmChallengeConfig> items) {
    return [
      for (var i = 0; i < items.length; i++)
        items[i].copyWith(sequenceOrder: i + 1),
    ];
  }

  void _addChallenge(ChallengeType type) {
    if (_selected.length >= widget.maxChallenges) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Maksimal ${widget.maxChallenges} tantangan per alarm agar tetap nyaman.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }
    setState(() {
      _selected = _reindexed([
        ..._selected,
        AlarmChallengeConfig(
          id: _nextId++,
          type: type,
          difficulty: ChallengeDifficulty.medium,
          sequenceOrder: _selected.length + 1,
        ),
      ]);
    });
  }

  void _removeAt(int index) {
    setState(() {
      final copy = List<AlarmChallengeConfig>.from(_selected)..removeAt(index);
      _selected = _reindexed(copy);
    });
  }

  void _move(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _selected.length) return;
    setState(() {
      final copy = List<AlarmChallengeConfig>.from(_selected);
      final item = copy.removeAt(index);
      copy.insert(target, item);
      _selected = _reindexed(copy);
    });
  }

  void _changeDifficulty(int index, ChallengeDifficulty difficulty) {
    setState(() {
      final copy = List<AlarmChallengeConfig>.from(_selected);
      copy[index] = copy[index].copyWith(difficulty: difficulty);
      _selected = _reindexed(copy);
    });
  }

  String get _intensitySummary {
    if (_selected.isEmpty) return 'Tanpa Tantangan';
    final score = _selected.fold<int>(0, (acc, c) {
      final weight = switch (c.difficulty) {
        ChallengeDifficulty.easy => 1,
        ChallengeDifficulty.medium => 2,
        ChallengeDifficulty.hard => 3,
      };
      return acc + weight;
    });
    if (score <= 2) return 'Ringan';
    if (score <= 5) return 'Seimbang';
    return 'Anti Ketiduran';
  }

  Future<void> _testSequence() async {
    if (_selected.isEmpty) return;
    await Navigator.of(context).push<ChallengeRunResult>(
      MaterialPageRoute(
        builder: (_) => ChallengeRunnerPage(
          session: ChallengeRunSession(
            alarmLabel: '${widget.alarmLabel} (Uji Coba)',
            challenges: _selected,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WakeQuestColors.canvas,
      appBar: AppBar(
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Center(
            child: BrutalSquareActionButton(
              icon: Icons.arrow_back_rounded,
              tooltip: 'Kembali',
              size: 40,
              onTap: () => Navigator.of(context).pop(),
            ),
          ),
        ),
        title: const Text('Atur Tantangan Bangun'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Summary & intensity banner
                BrutalFolderCard(
                  key: const Key('challenge-config-summary-card'),
                  tabColor: WakeQuestColors.popPurple,
                  tabLabel: 'KOMBINASI TANTANGAN',
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      const BrutalIconSquare(
                        icon: Icons.psychology_rounded,
                        color: WakeQuestColors.popPurple,
                        size: 42,
                        iconSize: 22,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_selected.length}/${widget.maxChallenges} Tantangan Dipilih',
                              key: const Key('challenge-config-count'),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: WakeQuestColors.ink,
                              ),
                            ),
                            Text(
                              'Intensitas: $_intensitySummary · Dijalankan berurutan',
                              key: const Key('challenge-config-intensity'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: WakeQuestColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_selected.isNotEmpty)
                        OutlinedButton.icon(
                          key: const Key('config-test-sequence-button'),
                          onPressed: _testSequence,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            minimumSize: const Size(0, 36),
                          ),
                          icon: const Icon(Icons.play_arrow_rounded, size: 17),
                          label: const Text(
                            'Uji',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Catalog of all 6 challenge types
                const Text(
                  'Pilih Jenis Tantangan',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: WakeQuestColors.ink,
                  ),
                ),
                const SizedBox(height: 10),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: ChallengeType.values.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.18,
                  ),
                  itemBuilder: (context, index) {
                    final type = ChallengeType.values[index];
                    final countSelected =
                        _selected.where((c) => c.type == type).length;
                    final accent = _accentFor(type);

                    return BrutalBox(
                      key: Key('config-catalog-${type.code}'),
                      color: WakeQuestColors.card,
                      radius: 15,
                      shadowOffset: const Offset(3, 3),
                      onTap: () => _addChallenge(type),
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              BrutalIconSquare(
                                icon: type.icon,
                                color: accent,
                                size: 36,
                                iconSize: 19,
                              ),
                              const Spacer(),
                              BrutalTag(
                                label: countSelected > 0
                                    ? 'Aktif ($countSelected)'
                                    : '+ Tambah',
                                color: countSelected > 0
                                    ? WakeQuestColors.popLime
                                    : WakeQuestColors.surfaceTint,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            type.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w900,
                              color: WakeQuestColors.ink,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Expanded(
                            child: Text(
                              type.description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: WakeQuestColors.inkMuted,
                                height: 1.25,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 20),

                // Active ordered sequence list
                const Text(
                  'Urutan Tantangan Terpilih',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: WakeQuestColors.ink,
                  ),
                ),
                const SizedBox(height: 10),
                if (_selected.isEmpty)
                  BrutalBox(
                    key: const Key('challenge-config-empty'),
                    color: WakeQuestColors.surfaceTint,
                    radius: 14,
                    shadowOffset: const Offset(2, 2),
                    padding: const EdgeInsets.all(16),
                    child: const Text(
                      'Belum ada tantangan dipilih. Ketuk kartu di atas untuk menambahkan tantangan bangun.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: WakeQuestColors.inkMuted,
                      ),
                    ),
                  )
                else
                  for (var i = 0; i < _selected.length; i++) ...[
                    _SelectedChallengeTile(
                      index: i,
                      total: _selected.length,
                      challenge: _selected[i],
                      accent: _accentFor(_selected[i].type),
                      onMoveUp: i > 0 ? () => _move(i, -1) : null,
                      onMoveDown:
                          i < _selected.length - 1 ? () => _move(i, 1) : null,
                      onRemove: () => _removeAt(i),
                      onDifficultyChanged: (d) => _changeDifficulty(i, d),
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          decoration: const BoxDecoration(
            color: WakeQuestColors.canvas,
            border: Border(
              top: BorderSide(color: WakeQuestColors.ink, width: 2),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        key: const Key('config-cancel-button'),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Batal'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        key: const Key('config-save-challenges-button'),
                        onPressed: () => Navigator.of(context).pop(_selected),
                        icon: const Icon(Icons.check_rounded),
                        label: Text('Simpan (${_selected.length})'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SelectedChallengeTile extends StatelessWidget {
  const _SelectedChallengeTile({
    required this.index,
    required this.total,
    required this.challenge,
    required this.accent,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onRemove,
    required this.onDifficultyChanged,
  });

  final int index;
  final int total;
  final AlarmChallengeConfig challenge;
  final Color accent;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback onRemove;
  final ValueChanged<ChallengeDifficulty> onDifficultyChanged;

  @override
  Widget build(BuildContext context) {
    return BrutalBox(
      key: Key('config-selected-item-$index'),
      color: WakeQuestColors.card,
      radius: 14,
      shadowOffset: const Offset(3, 3),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              BrutalIconSquare(
                icon: challenge.type.icon,
                color: accent,
                size: 36,
                iconSize: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${index + 1}. ${challenge.type.title}',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        color: WakeQuestColors.ink,
                      ),
                    ),
                    Text(
                      challenge.type.supportsDifficulty
                          ? 'Tingkat: ${challenge.difficulty.label}'
                          : 'Tantangan kontekstual lokal',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: WakeQuestColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: Key('config-move-up-$index'),
                tooltip: 'Naikkan urutan',
                onPressed: onMoveUp,
                icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                key: Key('config-move-down-$index'),
                tooltip: 'Turunkan urutan',
                onPressed: onMoveDown,
                icon: const Icon(Icons.arrow_downward_rounded, size: 18),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                key: Key('config-remove-$index'),
                tooltip: 'Hapus tantangan',
                onPressed: onRemove,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: WakeQuestColors.popPink,
                ),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          if (challenge.type.supportsDifficulty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                for (final diff in ChallengeDifficulty.values)
                  ChoiceChip(
                    key: Key('config-diff-$index-${diff.code}'),
                    label: Text(diff.label),
                    selected: challenge.difficulty == diff,
                    onSelected: (_) => onDifficultyChanged(diff),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
