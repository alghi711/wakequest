import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/features/challenges/models/challenge_combination_draft.dart';
import 'package:wakequest/features/challenges/models/challenge_run_state.dart';
import 'package:wakequest/features/challenges/presentation/sequential_challenge_runner_page.dart';
import 'package:wakequest/features/challenges/presentation/widgets/challenge_difficulty_selector.dart';
import 'package:wakequest/features/challenges/presentation/widgets/multi_challenge_picker.dart';
import 'package:wakequest/features/challenges/presentation/widgets/selected_challenge_summary_card.dart';
import 'package:wakequest/features/ringing/models/alarm_ring_session.dart';
import 'package:wakequest/features/ringing/presentation/alarm_ring_flow_page.dart';
import 'package:wakequest/features/ringing/presentation/widgets/alarm_completion_summary_sheet.dart';

/// Dedicated Neo-Brutalist Pop page for building, ordering, tuning, and testing
/// a multi-challenge combination chain attached to a WakeQuest alarm.
class ChallengeCombinationPage extends StatefulWidget {
  const ChallengeCombinationPage({
    super.key,
    this.initialDraft,
  });

  final ChallengeCombinationDraft? initialDraft;

  @override
  State<ChallengeCombinationPage> createState() =>
      _ChallengeCombinationPageState();
}

class _ChallengeCombinationPageState extends State<ChallengeCombinationPage> {
  late ChallengeCombinationDraft _draft;
  int _nextId = 200;
  String? _lastSimulationMessage;
  bool _lastSimulationSuccess = true;

  @override
  void initState() {
    super.initState();
    _draft = widget.initialDraft ?? ChallengeCombinationDraft.mockSample();
    for (final step in _draft.steps) {
      if (step.id >= _nextId) _nextId = step.id + 1;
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

  void _addStep(ChallengeType type) {
    if (_draft.isAtLimit) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Maksimal ${_draft.maxSteps} tantangan dalam satu rangkaian.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }
    setState(() {
      _draft = _draft.copyWith(
        steps: [
          ..._draft.steps,
          AlarmChallengeConfig(
            id: _nextId++,
            type: type,
            difficulty: ChallengeDifficulty.medium,
            sequenceOrder: _draft.stepCount + 1,
          ),
        ],
      );
    });
  }

  void _removeAt(int index) {
    final next = List<AlarmChallengeConfig>.from(_draft.steps)..removeAt(index);
    setState(() => _draft = _draft.copyWith(steps: next));
  }

  void _removeLastOfType(ChallengeType type) {
    final idx = _draft.steps.lastIndexWhere((s) => s.type == type);
    if (idx == -1) return;
    _removeAt(idx);
  }

  void _clearAll() {
    setState(() => _draft = _draft.copyWith(steps: const []));
  }

  void _applyPreset(ChallengeCombinationPreset preset) {
    final fresh = [
      for (final c in preset.challenges.take(_draft.maxSteps))
        c.copyWith(id: _nextId++),
    ];
    setState(() => _draft = _draft.copyWith(steps: fresh));
  }

  void _moveStep(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _draft.stepCount) return;
    final next = List<AlarmChallengeConfig>.from(_draft.steps);
    final item = next.removeAt(index);
    next.insert(target, item);
    setState(() => _draft = _draft.copyWith(steps: next));
  }

  void _onReorderItem(int oldIndex, int newIndex) {
    if (oldIndex == newIndex) return;
    final next = List<AlarmChallengeConfig>.from(_draft.steps);
    final item = next.removeAt(oldIndex);
    next.insert(newIndex, item);
    setState(() => _draft = _draft.copyWith(steps: next));
  }

  void _reverseOrder() {
    if (_draft.stepCount < 2) return;
    setState(() {
      _draft = _draft.copyWith(steps: _draft.steps.reversed.toList());
    });
  }

  void _sortByDifficultyAsc() {
    if (_draft.stepCount < 2) return;
    int weight(ChallengeDifficulty d) => switch (d) {
          ChallengeDifficulty.easy => 1,
          ChallengeDifficulty.medium => 2,
          ChallengeDifficulty.hard => 3,
        };
    final sorted = List<AlarmChallengeConfig>.from(_draft.steps)
      ..sort((a, b) => weight(a.difficulty).compareTo(weight(b.difficulty)));
    setState(() => _draft = _draft.copyWith(steps: sorted));
  }

  void _updateDifficulty(int index, ChallengeDifficulty difficulty) {
    final next = List<AlarmChallengeConfig>.from(_draft.steps);
    next[index] = next[index].copyWith(difficulty: difficulty);
    setState(() => _draft = _draft.copyWith(steps: next));
  }

  void _toggleRequired(int index, bool isRequired) {
    final next = List<AlarmChallengeConfig>.from(_draft.steps);
    next[index] = next[index].copyWith(isRequired: isRequired);
    setState(() => _draft = _draft.copyWith(steps: next));
  }

  Future<void> _previewCombination() async {
    if (_draft.steps.isEmpty) return;
    final result = await Navigator.of(context).push<ChallengeRunResult>(
      MaterialPageRoute(
        builder: (_) => SequentialChallengeRunnerPage(
          isSimulationMode: true,
          session: ChallengeRunSession(
            alarmLabel: '${_draft.alarmLabel} (Simulasi Gabungan)',
            challenges: _draft.steps,
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (result == null) {
      setState(() {
        _lastSimulationSuccess = false;
        _lastSimulationMessage =
            'Kembali dari uji coba — rangkaian tantangan tetap tersimpan untuk diedit.';
      });
      return;
    }
    final skipSuffix =
        result.skippedCount > 0 ? ', ${result.skippedCount} dilewati' : '';
    final msg = result.emergencyStopped
        ? 'Simulasi dihentikan darurat (${result.completedCount}/${result.totalCount} selesai$skipSuffix).'
        : 'Simulasi lulus ${result.completedCount}/${result.totalCount} tantangan$skipSuffix (${result.totalAttempts} percobaan)!';
    setState(() {
      _lastSimulationSuccess = !result.emergencyStopped;
      _lastSimulationMessage = msg;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _previewFullAlarmFlow() async {
    final now = DateTime.now();
    final mockAlarm = Alarm(
      id: 999,
      label: '${_draft.alarmLabel} (Simulasi)',
      hour: now.hour,
      minute: now.minute,
      challenges: _draft.steps,
      wakeupCheckDelayMin: 5,
      createdAt: now,
      updatedAt: now,
    );
    final summary = await Navigator.of(context).push<AlarmCompletionSummary>(
      MaterialPageRoute(
        builder: (_) => AlarmRingFlowPage(
          initialSession: AlarmRingSession.fromAlarm(mockAlarm, now: now),
        ),
      ),
    );
    if (!mounted) return;
    if (summary == null) {
      setState(() {
        _lastSimulationSuccess = false;
        _lastSimulationMessage =
            'Simulasi alarm ditutup sebelum selesai — pengaturan tetap terjaga.';
      });
      return;
    }
    final msg =
        'Simulasi alarm selesai: ${summary.challengesCompleted}/${summary.totalChallenges} tantangan (${summary.snoozeCount}x snooze).';
    setState(() {
      _lastSimulationSuccess = true;
      _lastSimulationMessage = msg;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          behavior: SnackBarBehavior.floating,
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
        title: const Text('Gabung Tantangan'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Chain overview hero card
                BrutalFolderCard(
                  key: const Key('combo-overview-card'),
                  tabColor: WakeQuestColors.popYellow,
                  tabLabel: 'RANGKAIAN TANTANGAN',
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const BrutalIconSquare(
                            icon: Icons.layers_rounded,
                            color: WakeQuestColors.popYellow,
                            size: 42,
                            iconSize: 22,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _draft.alarmLabel,
                                  key: const Key('combo-alarm-label'),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                    color: WakeQuestColors.ink,
                                  ),
                                ),
                                Text(
                                  '${_draft.stepCount}/${_draft.maxSteps} tahap (${_draft.requiredCount} wajib) · ${_draft.formattedEstimatedDuration} · ${_draft.intensityLabel}',
                                  key: const Key('combo-summary-metrics'),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: WakeQuestColors.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_draft.steps.isNotEmpty)
                            OutlinedButton.icon(
                              key: const Key('combo-preview-run-button'),
                              onPressed: _previewCombination,
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                minimumSize: const Size(0, 36),
                              ),
                              icon: const Icon(
                                Icons.play_arrow_rounded,
                                size: 17,
                              ),
                              label: const Text(
                                'Uji',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                        ],
                      ),
                      if (_draft.steps.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          key: const Key('combo-flow-chain'),
                          spacing: 6,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            for (var i = 0; i < _draft.stepCount; i++) ...[
                              BrutalTag(
                                label: '${i + 1}. ${_draft.steps[i].type.label}',
                                color: _accentFor(_draft.steps[i].type),
                              ),
                              if (i < _draft.stepCount - 1)
                                const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 14,
                                  color: WakeQuestColors.ink,
                                ),
                            ],
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        key: const Key('combo-test-drive-panel'),
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              key: const Key('combo-test-challenges-button'),
                              onPressed: _draft.steps.isEmpty
                                  ? null
                                  : _previewCombination,
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                minimumSize: const Size(0, 38),
                              ),
                              icon: const Icon(
                                Icons.play_arrow_rounded,
                                size: 17,
                              ),
                              label: const Text(
                                'Uji Tantangan',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton.icon(
                              key: const Key('combo-test-full-alarm-button'),
                              onPressed: _previewFullAlarmFlow,
                              style: FilledButton.styleFrom(
                                backgroundColor: WakeQuestColors.popLime,
                                foregroundColor: WakeQuestColors.ink,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                minimumSize: const Size(0, 38),
                              ),
                              icon: const Icon(
                                Icons.notifications_active_rounded,
                                size: 16,
                              ),
                              label: const Text(
                                'Simulasi Alarm',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (_lastSimulationMessage != null) ...[
                  const SizedBox(height: 12),
                  BrutalBox(
                    key: const Key('combo-last-simulation-banner'),
                    color: _lastSimulationSuccess
                        ? WakeQuestColors.popLime.withValues(alpha: 0.4)
                        : WakeQuestColors.popPeach.withValues(alpha: 0.45),
                    radius: 13,
                    shadowOffset: const Offset(2.5, 2.5),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _lastSimulationSuccess
                              ? Icons.check_circle_rounded
                              : Icons.replay_rounded,
                          size: 18,
                          color: WakeQuestColors.ink,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _lastSimulationMessage!,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: WakeQuestColors.ink,
                            ),
                          ),
                        ),
                        IconButton(
                          key: const Key('combo-dismiss-sim-banner'),
                          tooltip: 'Tutup ringkasan uji coba',
                          onPressed: () =>
                              setState(() => _lastSimulationMessage = null),
                          icon: const Icon(Icons.close_rounded, size: 16),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 18),

                // Multi-challenge picker with presets & category filters
                MultiChallengePicker(
                  selectedChallenges: _draft.steps,
                  maxSteps: _draft.maxSteps,
                  onAddType: _addStep,
                  onRemoveLastOfType: _removeLastOfType,
                  onApplyPreset: _applyPreset,
                ),
                const SizedBox(height: 18),

                // Selected challenges summary & counter card
                SelectedChallengeSummaryCard(
                  challenges: _draft.steps,
                  maxSteps: _draft.maxSteps,
                  onRemoveAt: _removeAt,
                  onClearAll: _clearAll,
                ),
                const SizedBox(height: 18),

                // Ordered steps list + quick reorder toolbar
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Urutan Eksekusi',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w900,
                          color: WakeQuestColors.ink,
                        ),
                      ),
                    ),
                    if (_draft.stepCount >= 2) ...[
                      OutlinedButton.icon(
                        key: const Key('combo-reverse-order-button'),
                        onPressed: _reverseOrder,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: const Size(0, 32),
                        ),
                        icon: const Icon(Icons.swap_vert_rounded, size: 15),
                        label: const Text(
                          'Balik',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                      const SizedBox(width: 6),
                      OutlinedButton.icon(
                        key: const Key('combo-sort-difficulty-button'),
                        onPressed: _sortByDifficultyAsc,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: const Size(0, 32),
                        ),
                        icon: const Icon(Icons.sort_rounded, size: 15),
                        label: const Text(
                          'Mudah→Sulit',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                if (_draft.steps.isEmpty)
                  BrutalBox(
                    key: const Key('combo-empty-state'),
                    color: WakeQuestColors.surfaceTint,
                    radius: 14,
                    shadowOffset: const Offset(2, 2),
                    padding: const EdgeInsets.all(16),
                    child: const Text(
                      'Belum ada tantangan dalam rangkaian. Ketuk salah satu tombol + di atas untuk memulai.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: WakeQuestColors.inkMuted,
                      ),
                    ),
                  )
                else
                  ReorderableListView.builder(
                    key: const Key('combo-reorderable-list'),
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    buildDefaultDragHandles: false,
                    onReorderItem: _onReorderItem,
                    itemCount: _draft.stepCount,
                    itemBuilder: (context, i) {
                      final step = _draft.steps[i];
                      return Padding(
                        key: ValueKey('combo-reorder-item-${step.id}'),
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _ComboStepCard(
                          index: i,
                          step: step,
                          accent: _accentFor(step.type),
                          onMoveUp: i > 0 ? () => _moveStep(i, -1) : null,
                          onMoveDown: i < _draft.stepCount - 1
                              ? () => _moveStep(i, 1)
                              : null,
                          onRemove: () => _removeAt(i),
                          onDifficultyChanged: (d) => _updateDifficulty(i, d),
                          onRequiredChanged: (val) => _toggleRequired(i, val),
                        ),
                      );
                    },
                  ),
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
                        key: const Key('combo-cancel-button'),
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
                        key: const Key('combo-save-button'),
                        onPressed: () => Navigator.of(context).pop(_draft.steps),
                        icon: const Icon(Icons.check_rounded),
                        label: Text('Simpan Gabungan (${_draft.stepCount})'),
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

class _ComboStepCard extends StatelessWidget {
  const _ComboStepCard({
    required this.index,
    required this.step,
    required this.accent,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onRemove,
    required this.onDifficultyChanged,
    required this.onRequiredChanged,
  });

  final int index;
  final AlarmChallengeConfig step;
  final Color accent;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback onRemove;
  final ValueChanged<ChallengeDifficulty> onDifficultyChanged;
  final ValueChanged<bool> onRequiredChanged;

  @override
  Widget build(BuildContext context) {
    return BrutalBox(
      key: Key('combo-step-card-$index'),
      color: WakeQuestColors.card,
      radius: 14,
      shadowOffset: const Offset(3, 3),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ReorderableDragStartListener(
                index: index,
                child: Padding(
                  key: Key('combo-drag-handle-$index'),
                  padding: const EdgeInsets.only(right: 6),
                  child: const Icon(
                    Icons.drag_indicator_rounded,
                    size: 18,
                    color: WakeQuestColors.inkMuted,
                  ),
                ),
              ),
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: WakeQuestColors.ink, width: 1.8),
                ),
                child: Text(
                  '${index + 1}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: WakeQuestColors.ink,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  step.type.title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: WakeQuestColors.ink,
                  ),
                ),
              ),
              IconButton(
                key: Key('combo-move-up-$index'),
                tooltip: 'Naikkan',
                onPressed: onMoveUp,
                icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                key: Key('combo-move-down-$index'),
                tooltip: 'Turunkan',
                onPressed: onMoveDown,
                icon: const Icon(Icons.arrow_downward_rounded, size: 18),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                key: Key('combo-remove-$index'),
                tooltip: 'Hapus',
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
          if (step.type.supportsDifficulty) ...[
            const SizedBox(height: 10),
            ChallengeDifficultySelector(
              challengeType: step.type,
              selected: step.difficulty,
              keyPrefix: 'combo-diff-$index',
              onChanged: onDifficultyChanged,
            ),
          ],
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: step.isRequired
                  ? WakeQuestColors.popLime.withValues(alpha: 0.28)
                  : WakeQuestColors.surfaceTint,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: WakeQuestColors.ink, width: 1.5),
            ),
            child: Row(
              children: [
                BrutalTag(
                  key: Key('combo-required-badge-$index'),
                  label: step.isRequired ? 'Wajib' : 'Opsional',
                  color: step.isRequired
                      ? WakeQuestColors.popLime
                      : WakeQuestColors.card,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    step.isRequired
                        ? 'Harus selesai untuk matikan alarm'
                        : 'Bisa dilewati saat alarm berbunyi',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: WakeQuestColors.inkMuted,
                    ),
                  ),
                ),
                Switch(
                  key: Key('combo-required-switch-$index'),
                  value: step.isRequired,
                  onChanged: onRequiredChanged,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
