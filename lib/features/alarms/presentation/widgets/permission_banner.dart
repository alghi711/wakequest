import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';

class PermissionBanner extends StatelessWidget {
  const PermissionBanner({
    super.key,
    required this.repository,
    required this.onDismiss,
    this.onManagePermissions,
  });

  final PermissionRepository repository;
  final VoidCallback onDismiss;
  final VoidCallback? onManagePermissions;

  Future<void> _openPermissionSheet(BuildContext context) async {
    if (onManagePermissions != null) {
      onManagePermissions!();
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: WakeQuestColors.canvas,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: WakeQuestColors.ink, width: 2.2),
      ),
      builder: (context) => _PermissionSetupSheet(repository: repository),
    );
  }

  @override
  Widget build(BuildContext context) {
    final missing = repository.missingPermissions;
    if (missing.isEmpty) return const SizedBox.shrink();

    final exactAlarmMissing =
        !repository.isGranted(AppPermissionType.exactAlarm);
    final criticalCount = repository.missingCriticalPermissions.length;

    final title = criticalCount > 0
        ? '$criticalCount izin penting alarm belum aktif'
        : 'Optimalkan keandalan alarm di latar belakang';

    final subtitle = exactAlarmMissing
        ? 'Izin Exact Alarm belum aktif — jadwal alarm memakai fallback perkiraan waktu Android. Aktifkan agar alarm berbunyi tepat waktu.'
        : 'Lengkapi izin layar penuh & hemat baterai agar alarm tetap andal saat layar terkunci.';

    return BrutalBox(
      key: const Key('permission-banner'),
      color: WakeQuestColors.popPeach,
      radius: 16,
      shadowOffset: const Offset(4, 4),
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const BrutalIconSquare(
                icon: Icons.shield_outlined,
                color: WakeQuestColors.popYellow,
                size: 38,
                iconSize: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        color: WakeQuestColors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: WakeQuestColors.ink,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: const Key('dismiss-permission-banner'),
                onPressed: onDismiss,
                tooltip: 'Tutup sementara',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                icon: const Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: WakeQuestColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final type in missing)
                BrutalTag(
                  label: type.shortLabel,
                  color: WakeQuestColors.card,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: onDismiss,
                child: const Text(
                  'Nanti saja',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: WakeQuestColors.ink,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                key: const Key('open-permission-sheet-button'),
                onPressed: () => _openPermissionSheet(context),
                style: FilledButton.styleFrom(
                  backgroundColor: WakeQuestColors.card,
                  foregroundColor: WakeQuestColors.ink,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                ),
                icon: const Icon(Icons.tune_rounded, size: 16),
                label: const Text('Atur Izin'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PermissionSetupSheet extends StatelessWidget {
  const _PermissionSetupSheet({required this.repository});

  final PermissionRepository repository;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: repository,
      builder: (context, _) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: WakeQuestColors.ink,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Izin Keandalan Alarm Android',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    color: WakeQuestColors.ink,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'WakeQuest berjalan 100% lokal tanpa server. Izin berikut memastikan alarm tetap berbunyi saat layar terkunci atau aplikasi ditutup.',
                  style: TextStyle(
                    fontSize: 13,
                    color: WakeQuestColors.inkMuted,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 16),
                for (final type in AppPermissionType.values) ...[
                  _PermissionRow(
                    type: type,
                    granted: repository.isGranted(type),
                    onToggle: (granted) =>
                        repository.setPermission(type, granted),
                  ),
                  const SizedBox(height: 10),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Tutup'),
                      ),
                    ),
                    if (!repository.allGranted) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          key: const Key('grant-all-permissions-button'),
                          onPressed: () {
                            repository.grantAll();
                            Navigator.of(context).pop();
                          },
                          child: const Text('Aktifkan Semua'),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({
    required this.type,
    required this.granted,
    required this.onToggle,
  });

  final AppPermissionType type;
  final bool granted;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    return BrutalBox(
      color: WakeQuestColors.card,
      radius: 14,
      shadowOffset: const Offset(3, 3),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BrutalIconSquare(
            icon: granted
                ? Icons.check_rounded
                : Icons.warning_amber_rounded,
            color: granted
                ? WakeQuestColors.popGreen
                : WakeQuestColors.popPeach,
            size: 34,
            iconSize: 18,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  type.title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: WakeQuestColors.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  granted
                      ? 'Izin aktif — siap digunakan.'
                      : type.impactWhenDenied,
                  style: const TextStyle(
                    fontSize: 12,
                    color: WakeQuestColors.inkMuted,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (granted)
            const BrutalTag(
              label: 'Aktif',
              color: WakeQuestColors.popLime,
            )
          else
            OutlinedButton(
              key: Key('grant-permission-${type.name}'),
              onPressed: () => onToggle(true),
              style: OutlinedButton.styleFrom(
                backgroundColor: WakeQuestColors.popYellow,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: const Size(0, 34),
              ),
              child: const Text('Aktifkan', style: TextStyle(fontSize: 12)),
            ),
        ],
      ),
    );
  }
}
