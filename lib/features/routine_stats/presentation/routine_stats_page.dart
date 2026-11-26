import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/features/routine_stats/models/routine_stats_models.dart';

/// Neo-Brutalist Pop hub page for Morning Routine checklist & Alarm Statistics
/// running 100% locally on mock/local data.
class RoutineStatsPage extends StatefulWidget {
  const RoutineStatsPage({
    super.key,
    this.initialTab = RoutineStatsTab.routine,
    this.initialItems,
    this.initialHistory,
    this.onOpenRoutineEditor,
  });

  final RoutineStatsTab initialTab;
  final List<RoutineChecklistItem>? initialItems;
  final List<WakeUpHistoryEntry>? initialHistory;
  final VoidCallback? onOpenRoutineEditor;

  @override
  State<RoutineStatsPage> createState() => _RoutineStatsPageState();
}

class _RoutineStatsPageState extends State<RoutineStatsPage> {
  late RoutineStatsTab _activeTab;
  late List<RoutineChecklistItem> _items;
  late List<WakeUpHistoryEntry> _history;
  StatsRangeFilter _rangeFilter = StatsRangeFilter.sevenDays;

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab;
    _items = List<RoutineChecklistItem>.from(
      widget.initialItems ?? RoutineChecklistItem.mockDefaults(),
    );
    _history = List<WakeUpHistoryEntry>.from(
      widget.initialHistory ?? WakeUpHistoryEntry.mockSevenDays(),
    );
  }

  List<RoutineChecklistItem> get _enabledItems =>
      _items.where((i) => i.isEnabled).toList(growable: false);

  int get _completedCount =>
      _enabledItems.where((i) => i.isCompleted).length;

  int get _progressPercent {
    final enabled = _enabledItems;
    if (enabled.isEmpty) return 0;
    return ((_completedCount * 100) / enabled.length).round();
  }

  void _toggleItem(int id) {
    setState(() {
      _items = _items.map((item) {
        if (item.id == id) {
          return item.copyWith(
            isCompleted: !item.isCompleted,
            isSkipped: false,
          );
        }
        return item;
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final stats = AlarmStatsSummary.fromEntries(_history);

    return Scaffold(
      backgroundColor: WakeQuestColors.canvas,
      appBar: AppBar(
        title: const Text('Rutinitas & Statistik'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: BrutalTag(
                label: 'STREAK ${stats.currentStreakDays} HARI',
                color: WakeQuestColors.popYellow,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
          children: [
            _buildTabSwitcher(),
            const SizedBox(height: 16),
            if (_activeTab == RoutineStatsTab.routine)
              _buildRoutineTab()
            else
              _buildStatsTab(stats),
          ],
        ),
      ),
    );
  }

  Widget _buildTabSwitcher() {
    return Row(
      children: [
        Expanded(
          child: BrutalBox(
            key: const ValueKey('tab-morning-routine'),
            color: _activeTab == RoutineStatsTab.routine
                ? WakeQuestColors.popYellow
                : WakeQuestColors.card,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
            shadowOffset: _activeTab == RoutineStatsTab.routine
                ? const Offset(4, 4)
                : const Offset(2, 2),
            onTap: () => setState(() => _activeTab = RoutineStatsTab.routine),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.checklist_rounded,
                    size: 18, color: WakeQuestColors.ink),
                SizedBox(width: 8),
                Text(
                  'Rutinitas Pagi',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13.5,
                    color: WakeQuestColors.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: BrutalBox(
            key: const ValueKey('tab-wake-stats'),
            color: _activeTab == RoutineStatsTab.stats
                ? WakeQuestColors.popPurple
                : WakeQuestColors.card,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
            shadowOffset: _activeTab == RoutineStatsTab.stats
                ? const Offset(4, 4)
                : const Offset(2, 2),
            onTap: () => setState(() => _activeTab = RoutineStatsTab.stats),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.bar_chart_rounded,
                    size: 18, color: WakeQuestColors.ink),
                SizedBox(width: 8),
                Text(
                  'Statistik Bangun',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13.5,
                    color: WakeQuestColors.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRoutineTab() {
    final activeItems = _enabledItems;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BrutalFolderCard(
          tabColor: WakeQuestColors.popGreen,
          tabLabel: 'PROGRES PAGI INI',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '$_completedCount dari ${activeItems.length} Selesai',
                    key: const ValueKey('routine-progress-headline'),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: WakeQuestColors.ink,
                    ),
                  ),
                  BrutalTag(
                    label: '$_progressPercent%',
                    color: _progressPercent == 100
                        ? WakeQuestColors.popGreen
                        : WakeQuestColors.popYellow,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: activeItems.isEmpty
                    ? 0
                    : _completedCount / activeItems.length,
                minHeight: 10,
                borderRadius: BorderRadius.circular(99),
                backgroundColor: WakeQuestColors.surfaceTint,
                color: WakeQuestColors.popGreen,
              ),
              const SizedBox(height: 8),
              Text(
                _progressPercent == 100
                    ? 'Luar biasa! Seluruh rutinitas pagimu tuntas.'
                    : 'Centang aktivitas satu per satu setelah alarm dimatikan.',
                style: const TextStyle(
                  fontSize: 12,
                  color: WakeQuestColors.inkMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Checklist Pagi',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: WakeQuestColors.ink,
              ),
            ),
            if (widget.onOpenRoutineEditor != null)
              OutlinedButton.icon(
                key: const ValueKey('open-routine-editor-btn'),
                onPressed: widget.onOpenRoutineEditor,
                icon: const Icon(Icons.tune_rounded, size: 16),
                label: const Text('Kelola Item'),
              ),
          ],
        ),
        const SizedBox(height: 10),
        for (final item in activeItems) ...[
          BrutalBox(
            key: ValueKey('routine-item-${item.id}'),
            color: item.isCompleted
                ? WakeQuestColors.surfaceTint
                : WakeQuestColors.card,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            shadowOffset: const Offset(3, 3),
            onTap: () => _toggleItem(item.id),
            child: Row(
              children: [
                BrutalIconSquare(
                  icon: item.isCompleted ? Icons.check_rounded : item.icon,
                  color: item.isCompleted
                      ? WakeQuestColors.popGreen
                      : WakeQuestColors.popYellow,
                  size: 38,
                  iconSize: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: WakeQuestColors.ink,
                          decoration: item.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Estimasi ${item.durationMin} menit',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: WakeQuestColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Checkbox(
                  key: ValueKey('routine-checkbox-${item.id}'),
                  value: item.isCompleted,
                  onChanged: (_) => _toggleItem(item.id),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _buildStatsTab(AlarmStatsSummary stats) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final filter in StatsRangeFilter.values)
              ChoiceChip(
                key: ValueKey('stats-filter-${filter.days}'),
                selected: _rangeFilter == filter,
                label: Text(filter.label),
                onSelected: (_) => setState(() => _rangeFilter = filter),
              ),
          ],
        ),
        const SizedBox(height: 14),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          mainAxisExtent: 126,
          children: [
            _StatKpiCard(
              title: 'Rata-rata Bangun',
              value: stats.averageWakeTimeLabel,
              accent: WakeQuestColors.popYellow,
              icon: Icons.access_time_filled_rounded,
            ),
            _StatKpiCard(
              title: 'Sukses Tantangan',
              value: '${stats.challengeSuccessPercent}%',
              accent: WakeQuestColors.popGreen,
              icon: Icons.emoji_events_rounded,
            ),
            _StatKpiCard(
              title: 'Total Snooze',
              value: '${stats.totalSnoozes}×',
              accent: WakeQuestColors.popPink,
              icon: Icons.snooze_rounded,
            ),
            _StatKpiCard(
              title: 'Rutinitas Tuntas',
              value: '${stats.routineAveragePercent}%',
              accent: WakeQuestColors.popSky,
              icon: Icons.checklist_rtl_rounded,
            ),
          ],
        ),
        const SizedBox(height: 16),
        BrutalFolderCard(
          tabColor: WakeQuestColors.popPurple,
          tabLabel: 'RIWAYAT BANGUN (${_rangeFilter.label.toUpperCase()})',
          child: Column(
            children: [
              for (var i = 0; i < _history.length; i++) ...[
                _HistoryRow(entry: _history[i]),
                if (i < _history.length - 1)
                  const Divider(height: 18, color: WakeQuestColors.ink),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _StatKpiCard extends StatelessWidget {
  const _StatKpiCard({
    required this.title,
    required this.value,
    required this.accent,
    required this.icon,
  });

  final String title;
  final String value;
  final Color accent;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return BrutalBox(
      color: WakeQuestColors.card,
      padding: const EdgeInsets.all(14),
      shadowOffset: const Offset(3, 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              BrutalIconSquare(icon: icon, color: accent, size: 34, iconSize: 18),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: WakeQuestColors.ink,
                ),
              ),
            ],
          ),
          Text(
            title,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: WakeQuestColors.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.entry});

  final WakeUpHistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        BrutalIconSquare(
          icon: entry.emergencyStopped
              ? Icons.emergency_rounded
              : Icons.wb_sunny_rounded,
          color: entry.emergencyStopped
              ? WakeQuestColors.popPink
              : WakeQuestColors.popLime,
          size: 38,
          iconSize: 18,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${entry.dateLabel} · ${entry.alarmLabel}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                  color: WakeQuestColors.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                entry.emergencyStopped
                    ? 'Hentikan Darurat · Snooze ${entry.snoozeCount}×'
                    : 'Tantangan ${entry.challengesCompleted}/${entry.challengesTotal} · Snooze ${entry.snoozeCount}× · Rutinitas ${entry.routineCompletionPercent}%',
                style: const TextStyle(
                  fontSize: 11.5,
                  color: WakeQuestColors.inkMuted,
                ),
              ),
            ],
          ),
        ),
        BrutalTag(
          label: entry.formattedWakeTime,
          color: WakeQuestColors.popYellow,
        ),
      ],
    );
  }
}
