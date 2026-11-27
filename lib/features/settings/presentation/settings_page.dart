import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/core/models/app_settings.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';

/// Main WakeQuest Settings & Permissions hub styled in Neo-Brutalist Pop.
/// Works out-of-the-box with local/mock defaults and supports live repository wiring.
class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    this.initialSettings,
    this.permissionRepository,
    this.onSettingsChanged,
    this.onOpenReliabilityDiagnostics,
    this.onOpenBatteryGuide,
    this.onResetOnboarding,
  });

  final AppSettings? initialSettings;
  final PermissionRepository? permissionRepository;
  final ValueChanged<AppSettings>? onSettingsChanged;
  final VoidCallback? onOpenReliabilityDiagnostics;
  final VoidCallback? onOpenBatteryGuide;
  final VoidCallback? onResetOnboarding;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late AppSettings _settings;
  late PermissionRepository _permissions;
  late bool _ownsPermissions;

  @override
  void initState() {
    super.initState();
    _settings = widget.initialSettings ?? AppSettings.defaults();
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

  void _updateSettings(AppSettings next) {
    setState(() => _settings = next.copyWith(updatedAt: DateTime.now()));
    widget.onSettingsChanged?.call(_settings);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _permissions,
      builder: (context, _) {
        final grantedCount = AppPermissionType.values
            .where((t) => _permissions.isGranted(t))
            .length;
        final totalPerms = AppPermissionType.values.length;

        return Scaffold(
          backgroundColor: WakeQuestColors.canvas,
          appBar: AppBar(
            title: const Text('Pengaturan & Izin'),
            actions: const [
              Padding(
                padding: EdgeInsets.only(right: 12),
                child: Center(
                  child: BrutalTag(
                    label: '100% OFFLINE',
                    color: WakeQuestColors.popLime,
                  ),
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 32),
              children: [
                _buildReadinessHero(grantedCount, totalPerms),
                const SizedBox(height: 16),
                _buildAlarmDefaultsSection(),
                const SizedBox(height: 16),
                _buildPermissionOverviewSection(),
                const SizedBox(height: 16),
                _buildPrivacyOfflineSection(),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildReadinessHero(int grantedCount, int totalPerms) {
    final allReady = grantedCount == totalPerms;
    return BrutalFolderCard(
      key: const ValueKey('settings-readiness-hero'),
      tabColor: allReady ? WakeQuestColors.popGreen : WakeQuestColors.popYellow,
      tabLabel: allReady ? 'ALARM SIAP PENUH' : 'PERLU PERHATIAN IZIN',
      child: Row(
        children: [
          BrutalIconSquare(
            icon: allReady
                ? Icons.verified_user_rounded
                : Icons.shield_outlined,
            color: allReady
                ? WakeQuestColors.popGreen
                : WakeQuestColors.popYellow,
            size: 48,
            iconSize: 24,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$grantedCount dari $totalPerms Izin Aktif',
                  key: const ValueKey('settings-permission-count'),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: WakeQuestColors.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  allReady
                      ? 'Exact Alarm, Notifikasi, Layar Penuh, dan Baterai sudah optimal.'
                      : 'Aktifkan izin yang kurang agar alarm tetap berbunyi saat layar terkunci.',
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
    );
  }

  Widget _buildAlarmDefaultsSection() {
    return BrutalFolderCard(
      tabColor: WakeQuestColors.popYellow,
      tabLabel: 'DEFAULT ALARM & VOLUME',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            key: const ValueKey('settings-gentle-wake-switch'),
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Gentle Wake Default',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 14,
                color: WakeQuestColors.ink,
              ),
            ),
            subtitle: const Text(
              'Naikkan volume alarm secara bertahap agar tidak mengejutkan.',
              style: TextStyle(fontSize: 12, color: WakeQuestColors.inkMuted),
            ),
            value: _settings.gentleWakeEnabled,
            onChanged: (v) =>
                _updateSettings(_settings.copyWith(gentleWakeEnabled: v)),
          ),
          const Divider(height: 18, color: WakeQuestColors.ink),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Batas Volume Aman Global',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                  color: WakeQuestColors.ink,
                ),
              ),
              BrutalTag(
                key: const ValueKey('settings-safe-volume-tag'),
                label: '${_settings.safeVolumeLimit}%',
                color: WakeQuestColors.popLime,
              ),
            ],
          ),
          Slider(
            key: const ValueKey('settings-safe-volume-slider'),
            value: _settings.safeVolumeLimit.toDouble(),
            min: 30,
            max: 95,
            divisions: 13,
            onChanged: (v) =>
                _updateSettings(_settings.copyWith(safeVolumeLimit: v.round())),
          ),
          const Divider(height: 18, color: WakeQuestColors.ink),
          const Text(
            'Durasi Snooze Default',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13.5,
              color: WakeQuestColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final mins in const [3, 5, 10, 15])
                ChoiceChip(
                  key: ValueKey('settings-snooze-min-$mins'),
                  selected: _settings.defaultSnoozeMinutes == mins,
                  label: Text('$mins mnt'),
                  onSelected: (_) => _updateSettings(
                    _settings.copyWith(defaultSnoozeMinutes: mins),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Batas Maksimal Snooze Default',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13.5,
              color: WakeQuestColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final count in const [0, 1, 2, 3, 5])
                ChoiceChip(
                  key: ValueKey('settings-snooze-max-$count'),
                  selected: _settings.maxSnoozeCount == count,
                  label: Text(count == 0 ? 'Tanpa Snooze' : '$count×'),
                  onSelected: (_) => _updateSettings(
                    _settings.copyWith(maxSnoozeCount: count),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionOverviewSection() {
    return BrutalFolderCard(
      tabColor: WakeQuestColors.popSky,
      tabLabel: 'IZIN SISTEM ANDROID',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < AppPermissionType.values.length; i++) ...[
            _PermissionOverviewRow(
              type: AppPermissionType.values[i],
              granted: _permissions.isGranted(AppPermissionType.values[i]),
              onAction: () => _permissions.setPermission(
                AppPermissionType.values[i],
                !_permissions.isGranted(AppPermissionType.values[i]),
              ),
            ),
            if (i < AppPermissionType.values.length - 1)
              const Divider(height: 18, color: WakeQuestColors.ink),
          ],
          if (!_permissions.allGranted) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const ValueKey('settings-grant-all-permissions-btn'),
                onPressed: _permissions.grantAll,
                icon: const Icon(Icons.verified_rounded, size: 18),
                label: const Text('Aktifkan Semua Izin'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPrivacyOfflineSection() {
    return BrutalFolderCard(
      tabColor: WakeQuestColors.popPurple,
      tabLabel: 'PRIVASI & ARSITEKTUR LOKAL',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              BrutalIconSquare(
                icon: Icons.offline_bolt_rounded,
                color: WakeQuestColors.popLime,
                size: 40,
                iconSize: 20,
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '100% Offline · Rp0 Server',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: WakeQuestColors.ink,
                      ),
                    ),
                    Text(
                      'Tanpa login, tanpa cloud, tanpa langganan. Seluruh alarm, foto, QR, dan statistik tersimpan lokal di SQLite.',
                      style: TextStyle(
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
          const BrutalTag(
            icon: Icons.emergency_rounded,
            label: 'Emergency Stop selalu tersedia tanpa tantangan',
            color: WakeQuestColors.popPink,
          ),
        ],
      ),
    );
  }
}

class _PermissionOverviewRow extends StatelessWidget {
  const _PermissionOverviewRow({
    required this.type,
    required this.granted,
    required this.onAction,
  });

  final AppPermissionType type;
  final bool granted;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        BrutalIconSquare(
          icon: granted ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
          color: granted ? WakeQuestColors.popGreen : WakeQuestColors.popPeach,
          size: 36,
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
                  fontWeight: FontWeight.w900,
                  color: WakeQuestColors.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                granted ? 'Aktif & siap digunakan.' : type.impactWhenDenied,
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
        OutlinedButton(
          key: ValueKey('settings-perm-btn-${type.name}'),
          onPressed: onAction,
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          ),
          child: Text(granted ? 'Aktif' : 'Atur'),
        ),
      ],
    );
  }
}
