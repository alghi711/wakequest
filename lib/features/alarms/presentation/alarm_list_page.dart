import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/repositories/alarm_repository.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';
import 'package:wakequest/features/alarms/presentation/widgets/alarm_card.dart';
import 'package:wakequest/features/alarms/presentation/widgets/alarm_list_summary_strip.dart';
import 'package:wakequest/features/alarms/presentation/widgets/empty_alarm_state.dart';
import 'package:wakequest/features/alarms/presentation/widgets/next_alarm_banner.dart';
import 'package:wakequest/features/alarms/presentation/widgets/permission_banner.dart';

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
    this.permissionRepository,
    this.onCreateAlarm,
    this.onCreateQuickAlarm,
    this.onEditAlarm,
    this.onManagePermissions,
    this.onPreviewRing,
    this.onOpenRoutineStats,
    this.onOpenSettings,
  });

  final AlarmRepository repository;
  final PermissionRepository? permissionRepository;
  final VoidCallback? onCreateAlarm;
  final VoidCallback? onCreateQuickAlarm;
  final ValueChanged<Alarm>? onEditAlarm;
  final VoidCallback? onManagePermissions;
  final VoidCallback? onPreviewRing;
  final VoidCallback? onOpenRoutineStats;
  final VoidCallback? onOpenSettings;

  @override
  State<AlarmListPage> createState() => _AlarmListPageState();
}

class _AlarmListPageState extends State<AlarmListPage> {
  AlarmFilter _selectedFilter = AlarmFilter.all;
  DateTime _now = DateTime.now();
  Timer? _clockTimer;
  bool _permissionBannerDismissed = false;
  late final PermissionRepository _permissionRepository;
  late final bool _ownsPermissionRepository;

  @override
  void initState() {
    super.initState();
    _ownsPermissionRepository = widget.permissionRepository == null;
    _permissionRepository =
        widget.permissionRepository ?? MockPermissionRepository();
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
    if (_ownsPermissionRepository) {
      _permissionRepository.dispose();
    }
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
        title: const Row(
          children: [
            BrutalIconSquare(
              icon: Icons.delete_outline_rounded,
              color: WakeQuestColors.popPink,
              size: 36,
              iconSize: 19,
            ),
            SizedBox(width: 10),
            Expanded(child: Text('Hapus alarm?')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Alarm "${alarm.displayLabel}" pukul ${alarm.formattedTime} (${alarm.daysSummary}) akan dihapus dari daftar.',
              style: const TextStyle(height: 1.4, color: WakeQuestColors.ink),
            ),
            if (alarm.challenges.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Termasuk ${alarm.challenges.length} konfigurasi tantangan yang terpasang pada alarm ini.',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: WakeQuestColors.inkMuted,
                ),
              ),
            ],
          ],
        ),
        actions: [
          OutlinedButton(
            key: const Key('cancel-delete-alarm-button'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: const Key('confirm-delete-alarm-button'),
            style: FilledButton.styleFrom(
              backgroundColor: WakeQuestColors.popPink,
              foregroundColor: WakeQuestColors.ink,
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
      listenable: Listenable.merge([widget.repository, _permissionRepository]),
      builder: (context, _) {
        final allAlarms = widget.repository.alarms;
        final filteredAlarms = _applyFilter(allAlarms);
        final nextAlarm = widget.repository.nextActiveAlarm(_now);
        final activeCount = widget.repository.activeAlarms.length;
        final showPermissionBanner =
            !_permissionBannerDismissed && !_permissionRepository.allGranted;

        final onQuickAlarm = widget.onCreateQuickAlarm ??
            () => _showNotWiredHint('Quick Alarm');
        final onNewAlarm = widget.onCreateAlarm ??
            () => _showNotWiredHint('Buat Alarm Baru');

        return Scaffold(
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: CustomScrollView(
                  slivers: [
                    // Reference-style top utility row + bold editorial display title + Quick Action strip
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                BrutalSquareActionButton(
                                  key: const Key('preview-ring-button'),
                                  icon: Icons.wb_twilight_rounded,
                                  color: WakeQuestColors.popYellow,
                                  tooltip: 'Simulasi Layar Alarm',
                                  onTap: widget.onPreviewRing ?? () {},
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'WakeQuest',
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: -0.4,
                                          color: WakeQuestColors.ink,
                                        ),
                                      ),
                                      Text(
                                        'Daftar Alarm',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: WakeQuestColors.inkMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (widget.onOpenSettings != null) ...[
                                  BrutalSquareActionButton(
                                    key: const Key('open-settings-button'),
                                    icon: Icons.settings_rounded,
                                    color: WakeQuestColors.card,
                                    tooltip: 'Pengaturan & Izin',
                                    onTap: widget.onOpenSettings!,
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                if (widget.onOpenRoutineStats != null) ...[
                                  BrutalSquareActionButton(
                                    key: const Key('open-routine-stats-button'),
                                    icon: Icons.bar_chart_rounded,
                                    color: WakeQuestColors.popPurple,
                                    tooltip: 'Rutinitas & Statistik',
                                    onTap: widget.onOpenRoutineStats!,
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                BrutalSquareActionButton(
                                  key: const Key('quick-alarm-button'),
                                  icon: Icons.bolt_rounded,
                                  color: WakeQuestColors.popLime,
                                  tooltip: 'Quick Alarm',
                                  onTap: onQuickAlarm,
                                ),
                                const SizedBox(width: 8),
                                BrutalSquareActionButton(
                                  key: const Key('add-alarm-fab'),
                                  icon: Icons.add_rounded,
                                  color: WakeQuestColors.popYellow,
                                  tooltip: 'Alarm Baru',
                                  onTap: onNewAlarm,
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            const Text(
                              'Bangun tepat.\nTanpa drama.',
                              style: TextStyle(
                                fontSize: 30,
                                height: 1.08,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -1.1,
                                color: WakeQuestColors.ink,
                              ),
                            ),
                            const SizedBox(height: 14),
                            // Reference-style Quick Input Bar + Yellow [+] CTA
                            Row(
                              children: [
                                Expanded(
                                  child: BrutalBox(
                                    color: WakeQuestColors.card,
                                    radius: 13,
                                    shadowOffset: const Offset(3, 3),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 12,
                                    ),
                                    onTap: onQuickAlarm,
                                    child: const Row(
                                      children: [
                                        Icon(
                                          Icons.bolt_rounded,
                                          size: 18,
                                          color: WakeQuestColors.ink,
                                        ),
                                        SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'Bangunkan saya dalam 30 mnt...',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600,
                                              color: WakeQuestColors.inkMuted,
                                            ),
                                          ),
                                        ),
                                        Icon(
                                          Icons.arrow_forward_rounded,
                                          size: 17,
                                          color: WakeQuestColors.ink,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                BrutalBox(
                                  color: WakeQuestColors.popYellow,
                                  radius: 13,
                                  shadowOffset: const Offset(3, 3),
                                  onTap: onNewAlarm,
                                  child: const SizedBox(
                                    width: 48,
                                    height: 46,
                                    child: Icon(
                                      Icons.add_alarm_rounded,
                                      size: 22,
                                      color: WakeQuestColors.ink,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (showPermissionBanner)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
                        sliver: SliverToBoxAdapter(
                          child: PermissionBanner(
                            repository: _permissionRepository,
                            onDismiss: () {
                              setState(() {
                                _permissionBannerDismissed = true;
                              });
                            },
                            onManagePermissions: widget.onManagePermissions,
                          ),
                        ),
                      ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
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
                    if (allAlarms.isNotEmpty)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                        sliver: SliverToBoxAdapter(
                          child: AlarmListSummaryStrip(alarms: allAlarms),
                        ),
                      ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 2, 20, 14),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Koleksi Alarmku',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.3,
                                color: WakeQuestColors.ink,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final filter in AlarmFilter.values)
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
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (filteredAlarms.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: EmptyAlarmState(
                          isFiltered: _selectedFilter != AlarmFilter.all,
                          filterLabel: _selectedFilter.label,
                          onResetFilter: () {
                            setState(() {
                              _selectedFilter = AlarmFilter.all;
                            });
                          },
                          onCreateAlarm: onNewAlarm,
                          onCreateQuickAlarm: onQuickAlarm,
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                        sliver: SliverList.separated(
                          itemCount: filteredAlarms.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 16),
                          itemBuilder: (context, index) {
                            final alarm = filteredAlarms[index];
                            return Dismissible(
                              key: Key('alarm-dismissible-${alarm.id}'),
                              direction: DismissDirection.endToStart,
                              confirmDismiss: (_) =>
                                  _showDeleteConfirmDialog(alarm),
                              onDismissed: (_) => _deleteAlarmWithUndo(alarm),
                              background: Padding(
                                padding: const EdgeInsets.only(top: 22),
                                child: BrutalBox(
                                  color: WakeQuestColors.popPink,
                                  radius: 16,
                                  shadowOffset: const Offset(3, 3),
                                  padding: const EdgeInsets.only(right: 22),
                                  child: const Align(
                                    alignment: Alignment.centerRight,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.delete_outline_rounded,
                                          color: WakeQuestColors.ink,
                                        ),
                                        SizedBox(width: 6),
                                        Text(
                                          'Hapus',
                                          style: TextStyle(
                                            color: WakeQuestColors.ink,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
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
                                  final copy = widget.repository
                                      .duplicateAlarm(alarm.id);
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
          ),
        );
      },
    );
  }
}
