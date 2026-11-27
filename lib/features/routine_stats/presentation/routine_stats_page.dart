import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/core/services/routine_stats_data_bridge.dart';
import 'package:wakequest/features/routine_stats/models/routine_stats_models.dart';
import 'package:wakequest/features/routine_stats/presentation/widgets/routine_checklist_widget.dart';
import 'package:wakequest/features/routine_stats/presentation/widgets/routine_item_form_sheet.dart';
import 'package:wakequest/features/routine_stats/presentation/widgets/snooze_challenge_summary_card.dart';
import 'package:wakequest/features/routine_stats/presentation/widgets/wake_up_history_panel.dart';

/// Neo-Brutalist Pop hub page for Morning Routine checklist & Alarm Statistics
/// running 100% locally on mock/local data.
class RoutineStatsPage extends StatefulWidget {
  const RoutineStatsPage({
    super.key,
    this.initialTab = RoutineStatsTab.routine,
    this.initialItems,
    this.initialHistory,
    this.repositoryPort,
    this.onOpenRoutineEditor,
  });

  final RoutineStatsTab initialTab;
  final List<RoutineChecklistItem>? initialItems;
  final List<WakeUpHistoryEntry>? initialHistory;
  final RoutineStatsRepositoryPort? repositoryPort;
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
      widget.initialItems ??
          (widget.repositoryPort != null
              ? const <RoutineChecklistItem>[]
              : RoutineChecklistItem.mockDefaults()),
    );
    _history = List<WakeUpHistoryEntry>.from(
      widget.initialHistory ??
          (widget.repositoryPort != null
              ? const <WakeUpHistoryEntry>[]
              : WakeUpHistoryEntry.mockSevenDays()),
    );
    if (widget.repositoryPort != null) {
      unawaited(_hydrateFromLocalRepository());
    }
  }

  Future<void> _hydrateFromLocalRepository() async {
    final port = widget.repositoryPort;
    if (port == null) return;
    final loadedItems = await port.loadTodayChecklist();
    final loadedHistory = await port.loadWakeUpHistory(days: _rangeFilter.days);
    if (!mounted) return;
    setState(() {
      _items = List<RoutineChecklistItem>.from(loadedItems);
      _history = List<WakeUpHistoryEntry>.from(loadedHistory);
    });
  }

  Future<void> _switchRangeFilter(StatsRangeFilter filter) async {
    setState(() => _rangeFilter = filter);
    final port = widget.repositoryPort;
    if (port != null) {
      final loaded = await port.loadWakeUpHistory(days: filter.days);
      if (mounted) {
        setState(() => _history = List<WakeUpHistoryEntry>.from(loaded));
      }
    }
  }

  void _toggleItem(int id) {
    var nextCompleted = false;
    setState(() {
      _items = _items.map((item) {
        if (item.id == id) {
          nextCompleted = !item.isCompleted;
          return item.copyWith(
            isCompleted: nextCompleted,
            isSkipped: false,
          );
        }
        return item;
      }).toList();
    });
    final port = widget.repositoryPort;
    if (port != null) {
      unawaited(port.setItemCompleted(itemId: id, completed: nextCompleted));
    }
  }

  void _toggleSkip(int id) {
    var nextSkipped = false;
    setState(() {
      _items = _items.map((item) {
        if (item.id == id) {
          nextSkipped = !item.isSkipped;
          return item.copyWith(
            isSkipped: nextSkipped,
            isCompleted: false,
          );
        }
        return item;
      }).toList();
    });
    final port = widget.repositoryPort;
    if (port != null) {
      unawaited(port.setItemSkipped(itemId: id, skipped: nextSkipped));
    }
  }

  void _resetAllChecklist() {
    setState(() {
      _items = _items
          .map((item) => item.copyWith(isCompleted: false, isSkipped: false))
          .toList();
    });
    final port = widget.repositoryPort;
    if (port != null) {
      unawaited(port.resetChecklistForDate());
    }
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

  Future<void> _openAddActivitySheet() async {
    final result = await RoutineItemFormSheet.show(
      context,
      nextOrderIndex: _items.length,
    );
    if (result != null &&
        result.action == RoutineFormAction.saved &&
        mounted) {
      final port = widget.repositoryPort;
      if (port != null) {
        final persisted = await port.addRoutineItem(result.item);
        if (mounted) {
          setState(() => _items.add(persisted));
        }
      } else {
        setState(() => _items.add(result.item));
      }
    }
  }

  Widget _buildRoutineTab() {
    return RoutineChecklistWidget(
      items: _items,
      onToggleComplete: _toggleItem,
      onToggleSkip: _toggleSkip,
      onResetAll: _resetAllChecklist,
      onOpenEditor: widget.onOpenRoutineEditor ?? _openAddActivitySheet,
    );
  }

  Widget _buildStatsTab(AlarmStatsSummary stats) {
    if (_history.isEmpty) {
      return _EmptyStatsStateCard(
        onStartRoutine: () =>
            setState(() => _activeTab = RoutineStatsTab.routine),
        onLoadSampleData: () => setState(
          () => _history = List<WakeUpHistoryEntry>.from(
            WakeUpHistoryEntry.mockSevenDays(),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Wrap(
              spacing: 8,
              children: [
                for (final filter in StatsRangeFilter.values)
                  ChoiceChip(
                    key: ValueKey('stats-filter-${filter.days}'),
                    selected: _rangeFilter == filter,
                    label: Text(filter.label),
                    onSelected: (_) => unawaited(_switchRangeFilter(filter)),
                  ),
              ],
            ),
            TextButton(
              key: const ValueKey('stats-preview-empty-btn'),
              onPressed: () => setState(() => _history = <WakeUpHistoryEntry>[]),
              child: const Text('Lihat Kosong'),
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
          mainAxisExtent: 132,
          children: [
            _StatKpiCard(
              title: 'Rata-rata Bangun',
              subtitle: 'Dari ${stats.totalRecords} catatan',
              value: stats.averageWakeTimeLabel,
              accent: WakeQuestColors.popYellow,
              icon: Icons.access_time_filled_rounded,
            ),
            _StatKpiCard(
              title: 'Sukses Tantangan',
              subtitle: 'Streak ${stats.currentStreakDays} hari',
              value: '${stats.challengeSuccessPercent}%',
              accent: WakeQuestColors.popGreen,
              icon: Icons.emoji_events_rounded,
            ),
            _StatKpiCard(
              title: 'Total Snooze',
              subtitle: 'Periode ${_rangeFilter.label.toLowerCase()}',
              value: '${stats.totalSnoozes}×',
              accent: WakeQuestColors.popPink,
              icon: Icons.snooze_rounded,
            ),
            _StatKpiCard(
              title: 'Rutinitas Tuntas',
              subtitle: 'Rata-rata harian',
              value: '${stats.routineAveragePercent}%',
              accent: WakeQuestColors.popSky,
              icon: Icons.checklist_rtl_rounded,
            ),
          ],
        ),
        const SizedBox(height: 16),
        SnoozeChallengeSummaryCard(entries: _history),
        const SizedBox(height: 16),
        WakeUpHistoryPanel(
          entries: _history,
          rangeLabel: _rangeFilter.label.toUpperCase(),
        ),
        const SizedBox(height: 14),
        const Center(
          child: BrutalTag(
            icon: Icons.offline_pin_rounded,
            label: '100% Offline · Data tersimpan lokal di perangkat',
            color: WakeQuestColors.surfaceTint,
          ),
        ),
      ],
    );
  }
}

class _EmptyStatsStateCard extends StatelessWidget {
  const _EmptyStatsStateCard({
    required this.onStartRoutine,
    required this.onLoadSampleData,
  });

  final VoidCallback onStartRoutine;
  final VoidCallback onLoadSampleData;

  @override
  Widget build(BuildContext context) {
    return BrutalFolderCard(
      key: const ValueKey('stats-empty-state-card'),
      tabColor: WakeQuestColors.popPurple,
      tabLabel: 'BELUM ADA RIWAYAT',
      child: Column(
        children: [
          const SizedBox(height: 6),
          const BrutalIconSquare(
            icon: Icons.insights_rounded,
            color: WakeQuestColors.popYellow,
            size: 62,
            iconSize: 32,
          ),
          const SizedBox(height: 14),
          const Text(
            'Statistik Bangun Masih Kosong',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: WakeQuestColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Setelah kamu mematikan alarm pertama dan menyelesaikan tantangan bangun, ringkasan jam bangun, jumlah snooze, dan streak harian akan otomatis muncul di sini.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: WakeQuestColors.inkMuted,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),
          const BrutalTag(
            icon: Icons.lock_outline_rounded,
            label: '100% Lokal · Tanpa Cloud / Login',
            color: WakeQuestColors.popLime,
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey('stats-empty-load-sample-btn'),
                  onPressed: onLoadSampleData,
                  icon: const Icon(Icons.auto_graph_rounded, size: 17),
                  label: const Text('Contoh Data'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  key: const ValueKey('stats-empty-open-routine-btn'),
                  onPressed: onStartRoutine,
                  icon: const Icon(Icons.checklist_rounded, size: 17),
                  label: const Text('Buka Rutinitas'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatKpiCard extends StatelessWidget {
  const _StatKpiCard({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.accent,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final String value;
  final Color accent;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$title $value, $subtitle',
      child: BrutalBox(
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
                BrutalIconSquare(
                  icon: icon,
                  color: accent,
                  size: 34,
                  iconSize: 18,
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: WakeQuestColors.ink,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    color: WakeQuestColors.ink,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: WakeQuestColors.inkMuted,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
