import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';

/// Displays active permission confirmation status along with actionable
/// follow-up actions (test alarm simulation, re-check permissions, open guide).
class PermissionActiveConfirmationCard extends StatefulWidget {
  const PermissionActiveConfirmationCard({
    super.key,
    required this.repository,
    this.onTestAlarmSimulation,
    this.onOpenGuide,
    this.onRecheckStatus,
  });

  final PermissionRepository repository;
  final VoidCallback? onTestAlarmSimulation;
  final VoidCallback? onOpenGuide;
  final VoidCallback? onRecheckStatus;

  @override
  State<PermissionActiveConfirmationCard> createState() =>
      _PermissionActiveConfirmationCardState();
}

class _PermissionActiveConfirmationCardState
    extends State<PermissionActiveConfirmationCard> {
  DateTime? _lastVerifiedAt;

  void _handleRecheck() {
    widget.onRecheckStatus?.call();
    setState(() {
      _lastVerifiedAt = DateTime.now();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.repository,
      builder: (context, _) {
        final allGranted = widget.repository.allGranted;
        final allCritical = widget.repository.allCriticalGranted;
        final activeList = AppPermissionType.values
            .where((t) => widget.repository.isGranted(t))
            .toList(growable: false);
        final missingList = AppPermissionType.values
            .where((t) => !widget.repository.isGranted(t))
            .toList(growable: false);

        final Color tabColor;
        final String tabLabel;
        final IconData heroIcon;
        final String headline;
        final String subtitle;

        if (allGranted) {
          tabColor = WakeQuestColors.popGreen;
          tabLabel = 'KONFIRMASI IZIN AKTIF';
          heroIcon = Icons.verified_rounded;
          headline = 'Semua Izin Alarm Terkonfirmasi Aktif';
          subtitle =
              'Notifikasi, Exact Alarm, Layar Penuh, dan Baterai sudah siap. Lanjutkan uji simulasi alarm untuk memastikan pengalaman bangun optimal.';
        } else if (allCritical) {
          tabColor = WakeQuestColors.popLime;
          tabLabel = 'IZIN INTI AKTIF · REKOMENDASI LANJUTAN';
          heroIcon = Icons.check_circle_rounded;
          headline = 'Izin Inti Aktif (${activeList.length}/4)';
          subtitle =
              'Alarm sudah bisa berbunyi tepat waktu. Aktifkan pengecualian hemat baterai agar tetap stabil sepanjang malam.';
        } else {
          tabColor = WakeQuestColors.popPeach;
          tabLabel = 'MENUNGGU KONFIRMASI IZIN';
          heroIcon = Icons.pending_actions_rounded;
          headline = '${activeList.length} Aktif · ${missingList.length} Belum Aktif';
          subtitle =
              'Selesaikan izin penting yang masih tertunda melalui panduan izin agar status konfirmasi penuh aktif.';
        }

        return BrutalFolderCard(
          key: const ValueKey('permission-active-confirmation-card'),
          tabColor: tabColor,
          tabLabel: tabLabel,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BrutalIconSquare(
                    icon: heroIcon,
                    color: tabColor,
                    size: 44,
                    iconSize: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          headline,
                          key: const ValueKey('perm-confirm-headline'),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: WakeQuestColors.ink,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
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
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final type in AppPermissionType.values)
                    BrutalTag(
                      key: ValueKey('perm-confirm-pill-${type.name}'),
                      icon: widget.repository.isGranted(type)
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      label: _shortLabel(type),
                      color: widget.repository.isGranted(type)
                          ? WakeQuestColors.popGreen
                          : WakeQuestColors.surfaceTint,
                    ),
                ],
              ),
              if (_lastVerifiedAt != null) ...[
                const SizedBox(height: 10),
                BrutalTag(
                  key: const ValueKey('perm-confirm-verified-stamp'),
                  icon: Icons.task_alt_rounded,
                  label:
                      'Terverifikasi pukul ${_formatHm(_lastVerifiedAt!)} · ${activeList.length}/4 izin aktif',
                  color: WakeQuestColors.popSky,
                ),
              ],
              const Divider(height: 22, color: WakeQuestColors.ink),
              const Text(
                'Aksi Lanjutan',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                  color: WakeQuestColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (allCritical)
                    FilledButton.icon(
                      key: const ValueKey('perm-confirm-test-alarm-btn'),
                      onPressed: widget.onTestAlarmSimulation,
                      icon: const Icon(Icons.play_circle_fill_rounded, size: 18),
                      label: const Text('Uji Simulasi Alarm'),
                    )
                  else
                    FilledButton.icon(
                      key: const ValueKey('perm-confirm-continue-guide-btn'),
                      onPressed: widget.onOpenGuide,
                      icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                      label: const Text('Lanjutkan Panduan Izin'),
                    ),
                  OutlinedButton.icon(
                    key: const ValueKey('perm-confirm-recheck-btn'),
                    onPressed: _handleRecheck,
                    icon: const Icon(Icons.refresh_rounded, size: 17),
                    label: const Text('Verifikasi Ulang'),
                  ),
                  if (allCritical && widget.onOpenGuide != null)
                    OutlinedButton.icon(
                      key: const ValueKey('perm-confirm-review-guide-btn'),
                      onPressed: widget.onOpenGuide,
                      icon: const Icon(Icons.checklist_rounded, size: 17),
                      label: const Text('Tinjau Panduan'),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  static String _shortLabel(AppPermissionType type) {
    switch (type) {
      case AppPermissionType.notifications:
        return 'Notifikasi';
      case AppPermissionType.exactAlarm:
        return 'Exact Alarm';
      case AppPermissionType.fullScreenIntent:
        return 'Layar Penuh';
      case AppPermissionType.batteryOptimization:
        return 'Bebas Baterai';
    }
  }

  static String _formatHm(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }
}
