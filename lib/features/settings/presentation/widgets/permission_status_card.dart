import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';

/// Detailed Neo-Brutalist status card inspecting Android notification, exact
/// alarm, full-screen intent, and battery permissions with direct action buttons.
class PermissionStatusCard extends StatelessWidget {
  const PermissionStatusCard({
    super.key,
    required this.repository,
    this.onOpenSystemSettings,
    this.onRefresh,
  });

  final PermissionRepository repository;
  final ValueChanged<AppPermissionType>? onOpenSystemSettings;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: repository,
      builder: (context, _) {
        final total = AppPermissionType.values.length;
        final grantedCount = AppPermissionType.values
            .where((t) => repository.isGranted(t))
            .length;
        final criticalReady = repository.allCriticalGranted;

        return BrutalFolderCard(
          key: const ValueKey('permission-status-card'),
          tabColor: criticalReady
              ? WakeQuestColors.popGreen
              : WakeQuestColors.popPink,
          tabLabel: criticalReady
              ? 'IZIN ALARM & NOTIFIKASI · OPTIMAL'
              : 'IZIN ALARM & NOTIFIKASI · PERLU AKSI',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$grantedCount dari $total Izin Terpenuhi',
                          key: const ValueKey('perm-card-summary-text'),
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w900,
                            color: WakeQuestColors.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          criticalReady
                              ? 'Alarm & notifikasi darurat siap bekerja di latar belakang.'
                              : 'Aktifkan izin bertanda KRITIS untuk ketepatan bunyi alarm.',
                          style: const TextStyle(
                            fontSize: 12,
                            color: WakeQuestColors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (onRefresh != null)
                    IconButton(
                      key: const ValueKey('perm-card-refresh-btn'),
                      tooltip: 'Periksa ulang izin',
                      onPressed: onRefresh,
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              for (var i = 0; i < AppPermissionType.values.length; i++) ...[
                _PermissionStatusTile(
                  type: AppPermissionType.values[i],
                  granted: repository.isGranted(AppPermissionType.values[i]),
                  onAction: () {
                    final type = AppPermissionType.values[i];
                    if (onOpenSystemSettings != null) {
                      onOpenSystemSettings!(type);
                    } else {
                      repository.setPermission(
                        type,
                        !repository.isGranted(type),
                      );
                    }
                  },
                ),
                if (i < AppPermissionType.values.length - 1)
                  const SizedBox(height: 10),
              ],
              if (!repository.allGranted) ...[
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const ValueKey('settings-grant-all-permissions-btn'),
                    onPressed: repository.grantAll,
                    icon: const Icon(Icons.verified_rounded, size: 18),
                    label: const Text('Aktifkan Semua Izin'),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _PermissionStatusTile extends StatelessWidget {
  const _PermissionStatusTile({
    required this.type,
    required this.granted,
    required this.onAction,
  });

  final AppPermissionType type;
  final bool granted;
  final VoidCallback onAction;

  IconData get _icon {
    switch (type) {
      case AppPermissionType.exactAlarm:
        return Icons.alarm_on_rounded;
      case AppPermissionType.notifications:
        return Icons.notifications_active_rounded;
      case AppPermissionType.fullScreenIntent:
        return Icons.fullscreen_rounded;
      case AppPermissionType.batteryOptimization:
        return Icons.battery_charging_full_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: ValueKey('perm-status-tile-${type.name}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: granted
            ? WakeQuestColors.popGreen.withValues(alpha: 0.14)
            : WakeQuestColors.canvas,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: WakeQuestColors.ink, width: 1.8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BrutalIconSquare(
            icon: _icon,
            color: granted
                ? WakeQuestColors.popGreen
                : type.isCritical
                    ? WakeQuestColors.popPink
                    : WakeQuestColors.popPeach,
            size: 38,
            iconSize: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      type.title,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        color: WakeQuestColors.ink,
                      ),
                    ),
                    BrutalTag(
                      key: ValueKey('perm-status-badge-${type.name}'),
                      label: granted
                          ? 'AKTIF'
                          : (type.isCritical ? 'KRITIS' : 'DISARANKAN'),
                      color: granted
                          ? WakeQuestColors.popGreen
                          : (type.isCritical
                              ? WakeQuestColors.popPink
                              : WakeQuestColors.popPeach),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  granted
                      ? 'Terverifikasi aktif pada perangkat.'
                      : type.impactWhenDenied,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: WakeQuestColors.inkMuted,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            key: ValueKey('settings-perm-btn-${type.name}'),
            onPressed: onAction,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            ),
            child: Text(granted ? 'Uji Mati' : 'Atur'),
          ),
        ],
      ),
    );
  }
}
