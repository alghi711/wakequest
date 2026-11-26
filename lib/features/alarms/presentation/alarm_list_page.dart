import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/repositories/alarm_repository.dart';
import 'package:wakequest/features/alarms/presentation/widgets/alarm_card.dart';
import 'package:wakequest/features/alarms/presentation/widgets/next_alarm_banner.dart';

enum AlarmFilter {
  all('Semua'),
  active('Aktif'),
  quick('Quick Alarm');

  const AlarmFilter(this.label);
  final String label;
}

class AlarmListPage extends StatefulWidget {
  const AlarmListPage({
    super.key,
    required this.repository,
    this.onCreateAlarm,
    this.onCreateQuickAlarm,
    this.onEditAlarm,
  });

  final AlarmRepository repository;
  final VoidCallback? onCreateAlarm;
  final VoidCallback? onCreateQuickAlarm;
  final ValueChanged<Alarm>? onEditAlarm;

  @override
  State<AlarmListPage> createState() => _AlarmListPageState();
}

class _AlarmListPageState extends State<AlarmListPage> {
  AlarmFilter _selectedFilter = AlarmFilter.all;
  DateTime _now = DateTime.now();
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _now = DateTime.now();
        });
      }
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  List<Alarm> _applyFilter(List<Alarm> allAlarms) {
    switch (_selectedFilter) {
      case AlarmFilter.all:
        return allAlarms;
      case AlarmFilter.active:
        return allAlarms.where((a) => a.enabled).toList(growable: false);
      case AlarmFilter.quick:
        return allAlarms.where((a) => a.quickAlarm).toList(growable: false);
    }
  }

  Future<bool> _showDeleteConfirmDialog(Alarm alarm) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: WakeQuestColors.surfaceDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: WakeQuestColors.borderDark),
        ),
        title: const Row(
          children: [
            Icon(
              Icons.delete_outline_rounded,
              color: WakeQuestColors.emergencyRed,
            ),
            SizedBox(width: 10),
            Text('Hapus alarm?'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Alarm "${alarm.displayLabel}" pukul ${alarm.formattedTime} (${alarm.daysSummary}) akan dihapus dari daftar.',
              style: const TextStyle(height: 1.4),
            ),
            if (alarm.challenges.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Termasuk ${alarm.challenges.length} konfigurasi tantangan yang terpasang pada alarm ini.',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: WakeQuestColors.textSecondaryDark,
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            key: const Key('cancel-delete-alarm-button'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: const Key('confirm-delete-alarm-button'),
            style: FilledButton.styleFrom(
              backgroundColor: WakeQuestColors.emergencyRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  void _deleteAlarmWithUndo(Alarm alarm) {
    widget.repository.deleteAlarm(alarm.id);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Alarm "${alarm.displayLabel}" (${alarm.formattedTime}) dihapus',
        ),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: 'Urungkan',
          onPressed: () {
            widget.repository.restoreAlarm(alarm);
          },
        ),
      ),
    );
  }

  Future<void> _confirmDelete(Alarm alarm) async {
    final confirmed = await _showDeleteConfirmDialog(alarm);
    if (confirmed && mounted) {
      _deleteAlarmWithUndo(alarm);
    }
  }

  void _handleToggleAlarm(Alarm alarm, bool enabled) {
    widget.repository.toggleAlarm(alarm.id, enabled);
    final updated = widget.repository.getById(alarm.id);
    if (!mounted || updated == null) return;

    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    final message = enabled
        ? 'Alarm "${updated.displayLabel}" aktif · ${updated.countdownText(_now)}'
        : 'Alarm "${updated.displayLabel}" dinonaktifkan';

    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
        action: SnackBarAction(
          label: 'Urungkan',
          onPressed: () {
            widget.repository.toggleAlarm(alarm.id, !enabled);
          },
        ),
      ),
    );
  }

  void _showNotWiredHint(String actionName) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$actionName akan segera tersedia pada task berikutnya.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.repository,
      builder: (context, _) {
        final allAlarms = widget.repository.alarms;
        final filteredAlarms = _applyFilter(allAlarms);
        final nextAlarm = widget.repository.nextActiveAlarm(_now);
        final activeCount = widget.repository.activeAlarms.length;

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 20,
            title: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        WakeQuestColors.accent,
                        WakeQuestColors.accentSoft,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.wb_twilight_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'WakeQuest',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                    Text(
                      'Daftar Alarm',
                      style: TextStyle(
                        fontSize: 12,
                        color: WakeQuestColors.textSecondaryDark,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 14),
                child: OutlinedButton.icon(
                  key: const Key('quick-alarm-button'),
                  onPressed: widget.onCreateQuickAlarm ??
                      () => _showNotWiredHint('Quick Alarm'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: WakeQuestColors.accentSoft,
                    side: BorderSide(
                      color: WakeQuestColors.accent.withValues(alpha: 0.45),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.bolt_rounded, size: 17),
                  label: const Text(
                    'Quick Alarm',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                    sliver: SliverToBoxAdapter(
                      child: NextAlarmBanner(
                        nextAlarm: nextAlarm,
                        activeCount: activeCount,
                        totalCount: allAlarms.length,
                        now: _now,
                        onTapAlarm: (alarm) {
                          if (widget.onEditAlarm != null) {
                            widget.onEditAlarm!(alarm);
                          } else {
                            _showNotWiredHint('Edit Alarm');
                          }
                        },
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
                    sliver: SliverToBoxAdapter(
                      child: Row(
                        children: [
                          for (final filter in AlarmFilter.values) ...[
                            ChoiceChip(
                              key: Key('filter-${filter.name}'),
                              label: Text(filter.label),
                              selected: _selectedFilter == filter,
                              onSelected: (_) {
                                setState(() {
                                  _selectedFilter = filter;
                                });
                              },
                            ),
                            const SizedBox(width: 8),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (filteredAlarms.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _EmptyAlarmView(
                        isFiltered: _selectedFilter != AlarmFilter.all,
                        filterLabel: _selectedFilter.label,
                        onResetFilter: () {
                          setState(() {
                            _selectedFilter = AlarmFilter.all;
                          });
                        },
                        onCreateAlarm: widget.onCreateAlarm ??
                            () => _showNotWiredHint('Buat Alarm Baru'),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
                      sliver: SliverList.separated(
                        itemCount: filteredAlarms.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final alarm = filteredAlarms[index];
                          return Dismissible(
                            key: Key('alarm-dismissible-${alarm.id}'),
                            direction: DismissDirection.endToStart,
                            confirmDismiss: (_) =>
                                _showDeleteConfirmDialog(alarm),
                            onDismissed: (_) => _deleteAlarmWithUndo(alarm),
                            background: Container(
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 24),
                              decoration: BoxDecoration(
                                color: WakeQuestColors.emergencyRed
                                    .withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: WakeQuestColors.emergencyRed
                                      .withValues(alpha: 0.45),
                                ),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.delete_outline_rounded,
                                    color: WakeQuestColors.emergencyRed,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Hapus',
                                    style: TextStyle(
                                      color: WakeQuestColors.emergencyRed,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            child: AlarmCard(
                              key: Key('alarm-card-${alarm.id}'),
                              alarm: alarm,
                              now: _now,
                              onToggle: (value) =>
                                  _handleToggleAlarm(alarm, value),
                              onTap: () {
                                if (widget.onEditAlarm != null) {
                                  widget.onEditAlarm!(alarm);
                                } else {
                                  _showNotWiredHint('Edit Alarm');
                                }
                              },
                              onDuplicate: () {
                                final copy =
                                    widget.repository.duplicateAlarm(alarm.id);
                                if (copy != null && mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Alarm diduplikat menjadi "${copy.displayLabel}"',
                                      ),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                }
                              },
                              onDelete: () => _confirmDelete(alarm),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            key: const Key('add-alarm-fab'),
            onPressed: widget.onCreateAlarm ??
                () => _showNotWiredHint('Buat Alarm Baru'),
            icon: const Icon(Icons.add_alarm_rounded),
            label: const Text(
              'Alarm Baru',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        );
      },
    );
  }
}

class _EmptyAlarmView extends StatelessWidget {
  const _EmptyAlarmView({
    required this.isFiltered,
    required this.filterLabel,
    required this.onResetFilter,
    required this.onCreateAlarm,
  });

  final bool isFiltered;
  final String filterLabel;
  final VoidCallback onResetFilter;
  final VoidCallback onCreateAlarm;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: WakeQuestColors.surfaceDark,
              shape: BoxShape.circle,
              border: Border.all(color: WakeQuestColors.borderDark),
            ),
            child: const Icon(
              Icons.alarm_add_rounded,
              size: 34,
              color: WakeQuestColors.accentSoft,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            isFiltered
                ? 'Tidak ada alarm di filter "$filterLabel"'
                : 'Belum ada alarm tersimpan',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: WakeQuestColors.textPrimaryDark,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            isFiltered
                ? 'Coba tampilkan semua alarm untuk melihat seluruh jadwal bangunmu.'
                : 'Buat alarm pertamamu dengan tantangan bangun dan rutinitas pagi.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13.5,
              color: WakeQuestColors.textSecondaryDark,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 20),
          if (isFiltered)
            OutlinedButton(
              onPressed: onResetFilter,
              child: const Text('Tampilkan Semua Alarm'),
            )
          else
            FilledButton.icon(
              onPressed: onCreateAlarm,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Buat Alarm Pertama'),
            ),
        ],
      ),
    );
  }
}
