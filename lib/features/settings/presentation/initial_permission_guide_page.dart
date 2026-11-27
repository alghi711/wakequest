import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';

/// 3-step Neo-Brutalist onboarding & Initial Permission Guide ("Panduan Izin Awal")
/// helping users grant Android Exact Alarm, Notifications, Full-Screen Intent,
/// and Battery Optimization permissions transparently.
class InitialPermissionGuidePage extends StatefulWidget {
  const InitialPermissionGuidePage({
    super.key,
    this.permissionRepository,
    this.onCompleted,
  });

  final PermissionRepository? permissionRepository;
  final ValueChanged<bool>? onCompleted;

  @override
  State<InitialPermissionGuidePage> createState() =>
      _InitialPermissionGuidePageState();
}

class _InitialPermissionGuidePageState
    extends State<InitialPermissionGuidePage> {
  int _stepIndex = 0;
  late PermissionRepository _permissions;
  late bool _ownsPermissions;

  @override
  void initState() {
    super.initState();
    _ownsPermissions = widget.permissionRepository == null;
    _permissions = widget.permissionRepository ?? MockPermissionRepository();
  }

  @override
  void dispose() {
    if (_ownsPermissions) {
      _permissions.dispose();
    }
    super.dispose();
  }

  void _finish() {
    final allCritical = _permissions.allCriticalGranted;
    widget.onCompleted?.call(allCritical);
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(allCritical);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _permissions,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: WakeQuestColors.canvas,
          appBar: AppBar(
            title: const Text('Panduan Izin Awal'),
            actions: [
              TextButton(
                key: const ValueKey('onboarding-skip-btn'),
                onPressed: _finish,
                child: const Text(
                  'Lewati',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: WakeQuestColors.ink,
                  ),
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
              children: [
                _buildStepBar(),
                const SizedBox(height: 18),
                if (_stepIndex == 0)
                  _buildWelcomeStep()
                else if (_stepIndex == 1)
                  _buildPermissionsStep()
                else
                  _buildSummaryStep(),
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
              child: Row(
                children: [
                  if (_stepIndex > 0) ...[
                    Expanded(
                      child: OutlinedButton(
                        key: const ValueKey('onboarding-prev-btn'),
                        onPressed: () => setState(() => _stepIndex--),
                        child: const Text('Kembali'),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      key: const ValueKey('onboarding-next-btn'),
                      onPressed: () {
                        if (_stepIndex < 2) {
                          setState(() => _stepIndex++);
                        } else {
                          _finish();
                        }
                      },
                      icon: Icon(
                        _stepIndex < 2
                            ? Icons.arrow_forward_rounded
                            : Icons.check_rounded,
                        size: 18,
                      ),
                      label: Text(
                        _stepIndex == 0
                            ? 'Lanjut ke Izin'
                            : _stepIndex == 1
                                ? 'Lihat Ringkasan'
                                : 'Mulai Gunakan WakeQuest',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildStepBar() {
    const labels = ['1. Kenalan', '2. Izin Android', '3. Siap'];
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          Expanded(
            child: BrutalBox(
              color: i == _stepIndex
                  ? WakeQuestColors.popYellow
                  : i < _stepIndex
                      ? WakeQuestColors.popGreen
                      : WakeQuestColors.card,
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
              shadowOffset: const Offset(2, 2),
              onTap: () => setState(() => _stepIndex = i),
              child: Text(
                labels[i],
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w900,
                  color: WakeQuestColors.ink,
                ),
              ),
            ),
          ),
          if (i < labels.length - 1) const SizedBox(width: 8),
        ],
      ],
    );
  }

  Widget _buildWelcomeStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BrutalFolderCard(
          tabColor: WakeQuestColors.popYellow,
          tabLabel: 'WAKEQUEST SMART ALARM',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              BrutalIconSquare(
                icon: Icons.wb_twilight_rounded,
                color: WakeQuestColors.popYellow,
                size: 56,
                iconSize: 28,
              ),
              SizedBox(height: 14),
              Text(
                'Bangun Tepat Waktu, 100% Offline',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                  color: WakeQuestColors.ink,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'Agar alarm dapat berbunyi tepat detik saat layar terkunci dan aplikasi tertutup, Android memerlukan beberapa izin sistem.',
                style: TextStyle(
                  fontSize: 13.5,
                  color: WakeQuestColors.inkMuted,
                  height: 1.45,
                ),
              ),
              SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  BrutalTag(
                    icon: Icons.offline_pin_rounded,
                    label: 'Tanpa Internet / Login',
                    color: WakeQuestColors.popLime,
                  ),
                  BrutalTag(
                    icon: Icons.emergency_rounded,
                    label: 'Emergency Stop Selalu Ada',
                    color: WakeQuestColors.popPink,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPermissionsStep() {
    final grantedCount = AppPermissionType.values
        .where((t) => _permissions.isGranted(t))
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Status Izin ($grantedCount/${AppPermissionType.values.length})',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: WakeQuestColors.ink,
              ),
            ),
            if (!_permissions.allGranted)
              OutlinedButton.icon(
                key: const ValueKey('onboarding-grant-all-btn'),
                onPressed: _permissions.grantAll,
                icon: const Icon(Icons.done_all_rounded, size: 16),
                label: const Text('Izinkan Semua'),
              ),
          ],
        ),
        const SizedBox(height: 10),
        for (final type in AppPermissionType.values) ...[
          _OnboardingPermissionCard(
            type: type,
            granted: _permissions.isGranted(type),
            onToggle: () => _permissions.setPermission(
              type,
              !_permissions.isGranted(type),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _buildSummaryStep() {
    final allCritical = _permissions.allCriticalGranted;
    final missing = _permissions.missingPermissions;

    return BrutalFolderCard(
      key: const ValueKey('onboarding-summary-card'),
      tabColor: allCritical ? WakeQuestColors.popGreen : WakeQuestColors.popPeach,
      tabLabel: allCritical ? 'SIAP DIGUNAKAN!' : 'MODE FALLBACK AKTIF',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BrutalIconSquare(
            icon: allCritical
                ? Icons.check_circle_rounded
                : Icons.info_outline_rounded,
            color:
                allCritical ? WakeQuestColors.popGreen : WakeQuestColors.popPeach,
            size: 52,
            iconSize: 26,
          ),
          const SizedBox(height: 14),
          Text(
            allCritical
                ? 'Semua Izin Kritis Aktif!'
                : '${missing.length} Izin Belum Diaktifkan',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: WakeQuestColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            allCritical
                ? 'Alarm WakeQuest siap berbunyi tepat waktu, menampilkan layar penuh, dan menjaga rutinitas pagimu.'
                : 'Kamu tetap bisa menggunakan WakeQuest. Untuk izin yang belum aktif, WakeQuest akan memakai mode fallback aman dan kamu bisa mengaktifkannya kapan saja di menu Pengaturan.',
            style: const TextStyle(
              fontSize: 13,
              color: WakeQuestColors.inkMuted,
              height: 1.4,
            ),
          ),
          if (missing.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final m in missing)
                  BrutalTag(
                    icon: Icons.warning_amber_rounded,
                    label: m.shortLabel,
                    color: WakeQuestColors.popPeach,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _OnboardingPermissionCard extends StatelessWidget {
  const _OnboardingPermissionCard({
    required this.type,
    required this.granted,
    required this.onToggle,
  });

  final AppPermissionType type;
  final bool granted;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return BrutalBox(
      key: ValueKey('onboarding-perm-card-${type.name}'),
      color: granted
          ? WakeQuestColors.popGreen.withValues(alpha: 0.16)
          : WakeQuestColors.card,
      padding: const EdgeInsets.all(14),
      shadowOffset: const Offset(3, 3),
      child: Row(
        children: [
          BrutalIconSquare(
            icon: granted ? Icons.check_rounded : Icons.security_rounded,
            color: granted ? WakeQuestColors.popGreen : WakeQuestColors.popYellow,
            size: 38,
            iconSize: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        type.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 13.5,
                          color: WakeQuestColors.ink,
                        ),
                      ),
                    ),
                    if (type.isCritical)
                      const BrutalTag(
                        label: 'KRITIS',
                        color: WakeQuestColors.popPink,
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  granted ? 'Izin aktif.' : type.impactWhenDenied,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: WakeQuestColors.inkMuted,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            key: ValueKey('onboarding-perm-action-${type.name}'),
            onPressed: onToggle,
            style: FilledButton.styleFrom(
              backgroundColor:
                  granted ? WakeQuestColors.popGreen : WakeQuestColors.popYellow,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            child: Text(granted ? 'Aktif' : 'Izinkan'),
          ),
        ],
      ),
    );
  }
}
