import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/features/routine_stats/models/routine_stats_models.dart';
import 'package:wakequest/features/routine_stats/presentation/widgets/routine_item_form_sheet.dart';

class MorningRoutineSessionSummary {
  const MorningRoutineSessionSummary({
    required this.completedCount,
    required this.skippedCount,
    required this.totalCount,
    required this.completionPercent,
    required this.finishedAt,
  });

  final int completedCount;
  final int skippedCount;
  final int totalCount;
  final int completionPercent;
  final DateTime finishedAt;
}

/// Focused post-alarm Morning Routine check-off screen with live daily progress
/// visualization, per-activity check/skip/edit, and add-activity support.
class MorningRoutineSessionPage extends StatefulWidget {
  const MorningRoutineSessionPage({
    super.key,
    this.alarmLabel = 'Alarm Pagi',
    this.initialItems,
    this.streakDays = 5,
    this.onFinished,
  });

  final String alarmLabel;
  final List<RoutineChecklistItem>? initialItems;
  final int streakDays;
  final ValueChanged<MorningRoutineSessionSummary>? onFinished;

  @override
  State<MorningRoutineSessionPage> createState() =>
      _MorningRoutineSessionPageState();
}

class _MorningRoutineSessionPageState extends State<MorningRoutineSessionPage> {
  late List<RoutineChecklistItem> _items;

  @override
  void initState() {
    super.initState();
    _items = List<RoutineChecklistItem>.from(
      widget.initialItems ?? RoutineChecklistItem.mockDefaults(),
    );
  }

  List<RoutineChecklistItem> get _activeItems =>
      _items.where((i) => i.isEnabled).toList(growable: false);

  int get _completedCount => _activeItems.where((i) => i.isCompleted).length;
  int get _skippedCount => _activeItems.where((i) => i.isSkipped).length;
  int get _percent {
    final active = _activeItems;
    if (active.isEmpty) return 100;
    return ((_completedCount * 100) / active.length).round();
  }

  void _toggleComplete(int id) {
    setState(() {
      _items = _items
          .map(
            (i) => i.id == id
                ? i.copyWith(isCompleted: !i.isCompleted, isSkipped: false)
                : i,
          )
          .toList();
    });
  }

  void _toggleSkip(int id) {
    setState(() {
      _items = _items
          .map(
            (i) => i.id == id
                ? i.copyWith(isSkipped: !i.isSkipped, isCompleted: false)
                : i,
          )
          .toList();
    });
  }

  void _markAllCompleted() {
    setState(() {
      _items = _items
          .map(
            (i) => i.isEnabled
                ? i.copyWith(isCompleted: true, isSkipped: false)
                : i,
          )
          .toList();
    });
  }

  Future<void> _openForm({RoutineChecklistItem? existing}) async {
    final res = await RoutineItemFormSheet.show(
      context,
      initialItem: existing,
      nextOrderIndex: _items.length,
    );
    if (res == null || !mounted) return;

    setState(() {
      if (res.action == RoutineFormAction.deleted) {
        _items.removeWhere((i) => i.id == res.item.id);
      } else if (existing != null) {
        _items = _items
            .map((i) => i.id == res.item.id ? res.item : i)
            .toList();
      } else {
        _items.add(res.item);
      }
    });
  }

  void _finishSession() {
    final summary = MorningRoutineSessionSummary(
      completedCount: _completedCount,
      skippedCount: _skippedCount,
      totalCount: _activeItems.length,
      completionPercent: _percent,
      finishedAt: DateTime.now(),
    );
    widget.onFinished?.call(summary);
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(summary);
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = _activeItems;
    final allDone = active.isNotEmpty && _completedCount == active.length;

    return Scaffold(
      backgroundColor: WakeQuestColors.canvas,
      appBar: AppBar(
        title: const Text('Rutinitas Pagi Hari Ini'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: BrutalTag(
                label: 'STREAK ${widget.streakDays} HARI',
                color: WakeQuestColors.popYellow,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 96),
          children: [
            BrutalFolderCard(
              tabColor: allDone
                  ? WakeQuestColors.popGreen
                  : WakeQuestColors.popYellow,
              tabLabel: allDone ? 'SEMPURNA!' : widget.alarmLabel.toUpperCase(),
              child: Row(
                children: [
                  SizedBox(
                    width: 68,
                    height: 68,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CircularProgressIndicator(
                          value: active.isEmpty
                              ? 1.0
                              : _completedCount / active.length,
                          strokeWidth: 8,
                          backgroundColor: WakeQuestColors.surfaceTint,
                          color: allDone
                              ? WakeQuestColors.popGreen
                              : WakeQuestColors.ink,
                        ),
                        Text(
                          '$_percent%',
                          key: const ValueKey('daily-progress-percent'),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: WakeQuestColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          allDone
                              ? 'Semua Aktivitas Tuntas!'
                              : '$_completedCount / ${active.length} Aktivitas Selesai',
                          key: const ValueKey('daily-progress-count'),
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w900,
                            color: WakeQuestColors.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          allDone
                              ? 'Hari dimulai dengan energi penuh. Pertahankan streak pagimu!'
                              : 'Centang setiap aktivitas yang sudah kamu lakukan pagi ini.',
                          style: const TextStyle(
                            fontSize: 12,
                            color: WakeQuestColors.inkMuted,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Daftar Aktivitas',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                    color: WakeQuestColors.ink,
                  ),
                ),
                Row(
                  children: [
                    if (!allDone && active.isNotEmpty)
                      TextButton(
                        key: const ValueKey('mark-all-routine-done-btn'),
                        onPressed: _markAllCompleted,
                        child: const Text('Centang Semua'),
                      ),
                    OutlinedButton.icon(
                      key: const ValueKey('add-routine-activity-btn'),
                      onPressed: () => _openForm(),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: const Text('Tambah'),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final item in active) ...[
              BrutalBox(
                key: ValueKey('session-routine-card-${item.id}'),
                color: item.isCompleted
                    ? WakeQuestColors.popGreen.withValues(alpha: 0.22)
                    : item.isSkipped
                        ? WakeQuestColors.popPeach.withValues(alpha: 0.35)
                        : WakeQuestColors.card,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                shadowOffset: const Offset(3, 3),
                onTap: () => _toggleComplete(item.id),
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
                            item.isSkipped
                                ? 'Dilewati hari ini'
                                : '${item.durationMin} menit',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: WakeQuestColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: ValueKey('session-edit-${item.id}'),
                      tooltip: 'Ubah',
                      onPressed: () => _openForm(existing: item),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                    ),
                    if (!item.isCompleted)
                      IconButton(
                        key: ValueKey('session-skip-${item.id}'),
                        tooltip: 'Lewati',
                        onPressed: () => _toggleSkip(item.id),
                        icon: const Icon(Icons.skip_next_rounded, size: 20),
                      ),
                    Checkbox(
                      key: ValueKey('session-check-${item.id}'),
                      value: item.isCompleted,
                      onChanged: (_) => _toggleComplete(item.id),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
          decoration: const BoxDecoration(
            color: WakeQuestColors.canvas,
            border: Border(
              top: BorderSide(color: WakeQuestColors.ink, width: 2),
            ),
          ),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const ValueKey('finish-routine-session-btn'),
              onPressed: _finishSession,
              icon: Icon(
                allDone ? Icons.celebration_rounded : Icons.check_rounded,
              ),
              label: Text(
                allDone
                    ? 'Selesai & Simpan Progres (100%)'
                    : 'Selesai Rutinitas ($_percent%)',
              ),
            ),
          ),
        ),
      ),
    );
  }
}
