import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/features/routine_stats/models/routine_stats_models.dart';

enum WakeHistoryFilter {
  all('Semua'),
  onTime('Tanpa Snooze'),
  snoozed('Ada Snooze'),
  emergency('Darurat');

  const WakeHistoryFilter(this.label);
  final String label;
}

/// Visual wake-up time trend chart & filterable daily wake-up history list
/// styled in WakeQuest's Neo-Brutalist Pop aesthetic.
class WakeUpHistoryPanel extends StatefulWidget {
  const WakeUpHistoryPanel({
    super.key,
    required this.entries,
    this.rangeLabel = '7 HARI',
  });

  final List<WakeUpHistoryEntry> entries;
  final String rangeLabel;

  @override
  State<WakeUpHistoryPanel> createState() => _WakeUpHistoryPanelState();
}

class _WakeUpHistoryPanelState extends State<WakeUpHistoryPanel> {
  WakeHistoryFilter _filter = WakeHistoryFilter.all;
  int? _highlightedEntryId;

  List<WakeUpHistoryEntry> get _filteredEntries {
    return widget.entries.where((e) {
      switch (_filter) {
        case WakeHistoryFilter.all:
          return true;
        case WakeHistoryFilter.onTime:
          return e.snoozeCount == 0 && !e.emergencyStopped;
        case WakeHistoryFilter.snoozed:
          return e.snoozeCount > 0;
        case WakeHistoryFilter.emergency:
          return e.emergencyStopped;
      }
    }).toList(growable: false);
  }

  WakeUpHistoryEntry? get _earliestEntry {
    if (widget.entries.isEmpty) return null;
    return widget.entries.reduce((a, b) {
      final aMin = a.wakeHour * 60 + a.wakeMinute;
      final bMin = b.wakeHour * 60 + b.wakeMinute;
      return aMin <= bMin ? a : b;
    });
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredEntries;
    final earliest = _earliestEntry;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.entries.isNotEmpty) ...[
          BrutalFolderCard(
            tabColor: WakeQuestColors.popSky,
            tabLabel: 'TREN JAM BANGUN (${widget.rangeLabel})',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (earliest != null)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Paling Pagi',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: WakeQuestColors.inkMuted,
                        ),
                      ),
                      BrutalTag(
                        icon: Icons.wb_twilight_rounded,
                        label:
                            '${earliest.dayShort} · ${earliest.formattedWakeTime}',
                        color: WakeQuestColors.popLime,
                      ),
                    ],
                  ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 128,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final entry in widget.entries.take(7).toList().reversed)
                        Expanded(
                          child: _WakeBarColumn(
                            entry: entry,
                            highlighted: _highlightedEntryId == entry.id,
                            onTap: () {
                              setState(() {
                                _highlightedEntryId =
                                    _highlightedEntryId == entry.id
                                        ? null
                                        : entry.id;
                              });
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final f in WakeHistoryFilter.values)
              ChoiceChip(
                key: ValueKey('history-filter-${f.name}'),
                selected: _filter == f,
                label: Text(f.label),
                onSelected: (_) => setState(() => _filter = f),
              ),
          ],
        ),
        const SizedBox(height: 12),
        BrutalFolderCard(
          tabColor: WakeQuestColors.popPurple,
          tabLabel: 'RIWAYAT BANGUN (${filtered.length})',
          child: filtered.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: Text(
                      'Belum ada catatan bangun pada filter ini.',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: WakeQuestColors.inkMuted,
                      ),
                    ),
                  ),
                )
              : Column(
                  children: [
                    for (var i = 0; i < filtered.length; i++) ...[
                      _WakeHistoryTile(
                        entry: filtered[i],
                        highlighted: _highlightedEntryId == filtered[i].id,
                      ),
                      if (i < filtered.length - 1)
                        const Divider(height: 18, color: WakeQuestColors.ink),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _WakeBarColumn extends StatelessWidget {
  const _WakeBarColumn({
    required this.entry,
    required this.highlighted,
    required this.onTap,
  });

  final WakeUpHistoryEntry entry;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Normalize 04:30..07:30 into visual bar height 28..82
    final totalMin = entry.wakeHour * 60 + entry.wakeMinute;
    final norm = ((totalMin - 270) / 180).clamp(0.15, 1.0);
    final barHeight = 24 + (norm * 56);
    final barColor = entry.emergencyStopped
        ? WakeQuestColors.popPink
        : entry.snoozeCount == 0
            ? WakeQuestColors.popGreen
            : WakeQuestColors.popYellow;

    return GestureDetector(
      key: ValueKey('wake-bar-${entry.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              entry.formattedWakeTime,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: highlighted ? FontWeight.w900 : FontWeight.w700,
                color: WakeQuestColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            Container(
              height: barHeight,
              decoration: BoxDecoration(
                color: barColor,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: WakeQuestColors.ink,
                  width: highlighted ? 2.6 : 1.8,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              entry.dayShort,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: WakeQuestColors.inkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WakeHistoryTile extends StatelessWidget {
  const _WakeHistoryTile({
    required this.entry,
    required this.highlighted,
  });

  final WakeUpHistoryEntry entry;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: ValueKey('wake-history-row-${entry.id}'),
      padding: highlighted
          ? const EdgeInsets.all(8)
          : const EdgeInsets.symmetric(vertical: 2),
      decoration: highlighted
          ? BoxDecoration(
              color: WakeQuestColors.popYellow.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: WakeQuestColors.ink, width: 1.5),
            )
          : null,
      child: Row(
        children: [
          BrutalIconSquare(
            icon: entry.emergencyStopped
                ? Icons.emergency_rounded
                : entry.snoozeCount == 0
                    ? Icons.wb_sunny_rounded
                    : Icons.snooze_rounded,
            color: entry.emergencyStopped
                ? WakeQuestColors.popPink
                : entry.snoozeCount == 0
                    ? WakeQuestColors.popLime
                    : WakeQuestColors.popYellow,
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
      ),
    );
  }
}
