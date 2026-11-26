import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/features/routine_stats/models/routine_stats_models.dart';

enum RoutineChecklistFilter {
  all('Semua'),
  pending('Belum'),
  done('Selesai');

  const RoutineChecklistFilter(this.label);
  final String label;
}

/// Interactive Neo-Brutalist Morning Routine checklist widget supporting
/// completion toggle, optional skip, filter chips, remaining-time estimate,
/// and reset-all controls.
class RoutineChecklistWidget extends StatefulWidget {
  const RoutineChecklistWidget({
    super.key,
    required this.items,
    required this.onToggleComplete,
    required this.onToggleSkip,
    this.onResetAll,
    this.onOpenEditor,
  });

  final List<RoutineChecklistItem> items;
  final ValueChanged<int> onToggleComplete;
  final ValueChanged<int> onToggleSkip;
  final VoidCallback? onResetAll;
  final VoidCallback? onOpenEditor;

  @override
  State<RoutineChecklistWidget> createState() => _RoutineChecklistWidgetState();
}

class _RoutineChecklistWidgetState extends State<RoutineChecklistWidget> {
  RoutineChecklistFilter _filter = RoutineChecklistFilter.all;

  List<RoutineChecklistItem> get _enabledItems =>
      widget.items.where((i) => i.isEnabled).toList(growable: false);

  List<RoutineChecklistItem> get _filteredItems {
    return _enabledItems.where((item) {
      switch (_filter) {
        case RoutineChecklistFilter.all:
          return true;
        case RoutineChecklistFilter.pending:
          return !item.isCompleted && !item.isSkipped;
        case RoutineChecklistFilter.done:
          return item.isCompleted;
      }
    }).toList(growable: false);
  }

  int get _remainingMinutes {
    var total = 0;
    for (final item in _enabledItems) {
      if (!item.isCompleted && !item.isSkipped) {
        total += item.durationMin;
      }
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _enabledItems;
    final completed = enabled.where((i) => i.isCompleted).length;
    final skipped = enabled.where((i) => i.isSkipped).length;
    final visible = _filteredItems;
    final percent =
        enabled.isEmpty ? 0 : ((completed * 100) / enabled.length).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BrutalFolderCard(
          tabColor: percent == 100
              ? WakeQuestColors.popGreen
              : WakeQuestColors.popYellow,
          tabLabel: percent == 100 ? 'RUTINITAS TUNTAS!' : 'PROGRES PAGI INI',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '$completed dari ${enabled.length} Selesai',
                    key: const ValueKey('routine-progress-headline'),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: WakeQuestColors.ink,
                    ),
                  ),
                  BrutalTag(
                    label: '$percent%',
                    color: percent == 100
                        ? WakeQuestColors.popGreen
                        : WakeQuestColors.popYellow,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: enabled.isEmpty ? 0 : completed / enabled.length,
                minHeight: 10,
                borderRadius: BorderRadius.circular(99),
                backgroundColor: WakeQuestColors.surfaceTint,
                color: WakeQuestColors.popGreen,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  BrutalTag(
                    icon: Icons.timer_outlined,
                    label: _remainingMinutes == 0
                        ? 'Semua selesai!'
                        : 'Sisa ±$_remainingMinutes mnt',
                    color: WakeQuestColors.surfaceTint,
                  ),
                  if (skipped > 0)
                    BrutalTag(
                      icon: Icons.skip_next_rounded,
                      label: '$skipped dilewati',
                      color: WakeQuestColors.popPeach,
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final f in RoutineChecklistFilter.values)
                    ChoiceChip(
                      key: ValueKey('routine-filter-${f.name}'),
                      selected: _filter == f,
                      label: Text(f.label),
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                ],
              ),
            ),
            if (widget.onResetAll != null && (completed > 0 || skipped > 0))
              TextButton(
                key: const ValueKey('routine-reset-all-btn'),
                onPressed: widget.onResetAll,
                child: const Text('Reset'),
              ),
            if (widget.onOpenEditor != null)
              OutlinedButton.icon(
                key: const ValueKey('open-routine-editor-btn'),
                onPressed: widget.onOpenEditor,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                ),
                icon: const Icon(Icons.tune_rounded, size: 16),
                label: const Text('Kelola'),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (visible.isEmpty)
          BrutalBox(
            padding: const EdgeInsets.all(18),
            child: Center(
              child: Text(
                _filter == RoutineChecklistFilter.pending
                    ? 'Tidak ada aktivitas tersisa. Pagi yang hebat!'
                    : 'Belum ada item di kategori ini.',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: WakeQuestColors.inkMuted,
                ),
              ),
            ),
          )
        else
          for (final item in visible) ...[
            BrutalBox(
              key: ValueKey('routine-item-${item.id}'),
              color: item.isCompleted
                  ? WakeQuestColors.surfaceTint
                  : item.isSkipped
                      ? WakeQuestColors.popPeach.withValues(alpha: 0.4)
                      : WakeQuestColors.card,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              shadowOffset: const Offset(3, 3),
              onTap: () => widget.onToggleComplete(item.id),
              child: Row(
                children: [
                  BrutalIconSquare(
                    icon: item.isCompleted
                        ? Icons.check_rounded
                        : item.isSkipped
                            ? Icons.skip_next_rounded
                            : item.icon,
                    color: item.isCompleted
                        ? WakeQuestColors.popGreen
                        : item.isSkipped
                            ? WakeQuestColors.popPeach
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
                          item.isSkipped
                              ? 'Dilewati hari ini'
                              : 'Estimasi ${item.durationMin} menit',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: WakeQuestColors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!item.isCompleted)
                    IconButton(
                      key: ValueKey('routine-skip-${item.id}'),
                      tooltip: item.isSkipped ? 'Batalkan lewati' : 'Lewati',
                      onPressed: () => widget.onToggleSkip(item.id),
                      icon: Icon(
                        item.isSkipped
                            ? Icons.undo_rounded
                            : Icons.skip_next_rounded,
                        size: 20,
                        color: WakeQuestColors.inkMuted,
                      ),
                    ),
                  Checkbox(
                    key: ValueKey('routine-checkbox-${item.id}'),
                    value: item.isCompleted,
                    onChanged: (_) => widget.onToggleComplete(item.id),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}
