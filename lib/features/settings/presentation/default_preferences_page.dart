import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/core/models/app_settings.dart';

/// Dedicated Default Preferences screen for Smart Snooze & Safe Volume / Gentle Wake.
/// Follows WakeQuest's Neo-Brutalist Pop style and returns the updated [AppSettings].
class DefaultPreferencesPage extends StatefulWidget {
  const DefaultPreferencesPage({
    super.key,
    this.initialSettings,
    this.onSaved,
  });

  final AppSettings? initialSettings;
  final ValueChanged<AppSettings>? onSaved;

  @override
  State<DefaultPreferencesPage> createState() => _DefaultPreferencesPageState();
}

class _DefaultPreferencesPageState extends State<DefaultPreferencesPage> {
  late AppSettings _draft;

  @override
  void initState() {
    super.initState();
    _draft = widget.initialSettings ?? AppSettings.defaults();
  }

  void _update(AppSettings next) {
    setState(() {
      _draft = next.copyWith(updatedAt: DateTime.now());
    });
  }

  void _resetToDefaults() {
    final defaults = AppSettings.defaults();
    _update(
      _draft.copyWith(
        defaultSnoozeMinutes: defaults.defaultSnoozeMinutes,
        maxSnoozeCount: defaults.maxSnoozeCount,
        gentleWakeEnabled: defaults.gentleWakeEnabled,
        safeVolumeLimit: defaults.safeVolumeLimit,
      ),
    );
  }

  void _saveAndClose() {
    final saved = _draft.copyWith(updatedAt: DateTime.now());
    widget.onSaved?.call(saved);
    Navigator.of(context).maybePop(saved);
  }

  @override
  Widget build(BuildContext context) {
    final safeTierColor = _draft.safeVolumeLimit <= 75
        ? WakeQuestColors.popGreen
        : _draft.safeVolumeLimit <= 85
            ? WakeQuestColors.popYellow
            : WakeQuestColors.popPink;

    final safeTierLabel = _draft.safeVolumeLimit <= 75
        ? 'NYAMAN DI TELINGA'
        : _draft.safeVolumeLimit <= 85
            ? 'BATAS AMAN STANDAR'
            : 'VOLUME TINGGI';

    return Scaffold(
      backgroundColor: WakeQuestColors.canvas,
      appBar: AppBar(
        title: const Text('Preferensi Bawaan'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: TextButton(
                key: const ValueKey('default-prefs-reset-btn'),
                onPressed: _resetToDefaults,
                child: const Text(
                  'Reset',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: WakeQuestColors.ink,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
          children: [
            _buildSummaryHero(),
            const SizedBox(height: 16),
            _buildSnoozeCard(),
            const SizedBox(height: 16),
            _buildVolumeCard(safeTierColor, safeTierLabel),
            const SizedBox(height: 16),
            _buildPresetsCard(),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
          decoration: const BoxDecoration(
            color: WakeQuestColors.card,
            border: Border(
              top: BorderSide(color: WakeQuestColors.ink, width: 2),
            ),
          ),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const ValueKey('default-prefs-save-btn'),
              onPressed: _saveAndClose,
              icon: const Icon(Icons.check_circle_rounded),
              label: const Text('Simpan Preferensi Bawaan'),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryHero() {
    return BrutalFolderCard(
      key: const ValueKey('default-prefs-summary-card'),
      tabColor: WakeQuestColors.popYellow,
      tabLabel: 'RINGKASAN BAWAAN ALARM BARU',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Diterapkan otomatis saat membuat alarm baru',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w900,
              color: WakeQuestColors.ink,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Anda tetap dapat menyesuaikan pengaturan per-alarm secara terpisah di layar Atur Alarm.',
            style: TextStyle(
              fontSize: 12,
              color: WakeQuestColors.inkMuted,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              BrutalTag(
                key: const ValueKey('default-prefs-summary-snooze'),
                icon: Icons.snooze_rounded,
                label: _draft.maxSnoozeCount == 0
                    ? 'Tanpa Snooze'
                    : '${_draft.defaultSnoozeMinutes} mnt · maks ${_draft.maxSnoozeCount}×',
                color: WakeQuestColors.popSky,
              ),
              BrutalTag(
                key: const ValueKey('default-prefs-summary-volume'),
                icon: Icons.volume_up_rounded,
                label: 'Maks ${_draft.safeVolumeLimit}%',
                color: WakeQuestColors.popLime,
              ),
              BrutalTag(
                key: const ValueKey('default-prefs-summary-gentle'),
                icon: Icons.graphic_eq_rounded,
                label: _draft.gentleWakeEnabled
                    ? 'Gentle Wake ON'
                    : 'Gentle Wake OFF',
                color: _draft.gentleWakeEnabled
                    ? WakeQuestColors.popGreen
                    : WakeQuestColors.popPeach,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSnoozeCard() {
    return BrutalFolderCard(
      tabColor: WakeQuestColors.popSky,
      tabLabel: 'SMART SNOOZE',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Durasi Snooze Default',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                        color: WakeQuestColors.ink,
                      ),
                    ),
                    Text(
                      'Jeda sebelum alarm berbunyi kembali.',
                      style: TextStyle(
                        fontSize: 12,
                        color: WakeQuestColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              BrutalTag(
                key: const ValueKey('default-prefs-snooze-min-value'),
                label: '${_draft.defaultSnoozeMinutes} menit',
                color: WakeQuestColors.popYellow,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final mins in const [3, 5, 10, 15, 20])
                ChoiceChip(
                  key: ValueKey('default-prefs-snooze-min-$mins'),
                  selected: _draft.defaultSnoozeMinutes == mins,
                  label: Text('$mins mnt'),
                  onSelected: (_) => _update(
                    _draft.copyWith(defaultSnoozeMinutes: mins),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Text(
                'Atur presisi (1–60 mnt):',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: WakeQuestColors.inkMuted,
                ),
              ),
              const Spacer(),
              BrutalSquareActionButton(
                key: const ValueKey('default-prefs-snooze-dec'),
                icon: Icons.remove_rounded,
                tooltip: 'Kurangi 1 menit',
                size: 36,
                color: WakeQuestColors.card,
                onTap: _draft.defaultSnoozeMinutes > 1
                    ? () => _update(
                          _draft.copyWith(
                            defaultSnoozeMinutes:
                                _draft.defaultSnoozeMinutes - 1,
                          ),
                        )
                    : () {},
              ),
              const SizedBox(width: 8),
              BrutalSquareActionButton(
                key: const ValueKey('default-prefs-snooze-inc'),
                icon: Icons.add_rounded,
                tooltip: 'Tambah 1 menit',
                size: 36,
                color: WakeQuestColors.popYellow,
                onTap: _draft.defaultSnoozeMinutes < 60
                    ? () => _update(
                          _draft.copyWith(
                            defaultSnoozeMinutes:
                                _draft.defaultSnoozeMinutes + 1,
                          ),
                        )
                    : () {},
              ),
            ],
          ),
          const Divider(height: 22, color: WakeQuestColors.ink),
          const Text(
            'Batas Maksimal Snooze',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 14,
              color: WakeQuestColors.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _draft.maxSnoozeCount == 0
                ? 'Tombol snooze disembunyikan; pengguna wajib menyelesaikan tantangan atau Emergency Stop.'
                : 'Setelah ${_draft.maxSnoozeCount}× snooze, tombol snooze akan otomatis dinonaktifkan.',
            style: const TextStyle(
              fontSize: 12,
              color: WakeQuestColors.inkMuted,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final count in const [0, 1, 2, 3, 5])
                ChoiceChip(
                  key: ValueKey('default-prefs-snooze-max-$count'),
                  selected: _draft.maxSnoozeCount == count,
                  label: Text(count == 0 ? 'Tanpa Snooze' : '$count×'),
                  onSelected: (_) => _update(
                    _draft.copyWith(maxSnoozeCount: count),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildVolumeCard(Color safeTierColor, String safeTierLabel) {
    final steps = _draft.gentleWakeEnabled
        ? <double>[0.2, 0.4, 0.6, 0.8, 1.0]
        : <double>[1.0, 1.0, 1.0, 1.0, 1.0];

    return BrutalFolderCard(
      tabColor: WakeQuestColors.popLime,
      tabLabel: 'GENTLE WAKE & VOLUME AMAN',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            key: const ValueKey('default-prefs-gentle-wake-switch'),
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Aktifkan Gentle Wake',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 14,
                color: WakeQuestColors.ink,
              ),
            ),
            subtitle: const Text(
              'Volume naik bertahap dari lembut menuju batas aman selama 30–60 detik pertama.',
              style: TextStyle(
                fontSize: 12,
                color: WakeQuestColors.inkMuted,
                height: 1.35,
              ),
            ),
            value: _draft.gentleWakeEnabled,
            onChanged: (v) => _update(_draft.copyWith(gentleWakeEnabled: v)),
          ),
          const Divider(height: 20, color: WakeQuestColors.ink),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Batas Volume Aman Maksimal',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                    color: WakeQuestColors.ink,
                  ),
                ),
              ),
              BrutalTag(
                key: const ValueKey('default-prefs-safe-volume-tag'),
                label: '${_draft.safeVolumeLimit}%',
                color: safeTierColor,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Slider(
            key: const ValueKey('default-prefs-safe-volume-slider'),
            value: _draft.safeVolumeLimit.toDouble().clamp(20, 95),
            min: 20,
            max: 95,
            divisions: 15,
            label: '${_draft.safeVolumeLimit}%',
            onChanged: (v) =>
                _update(_draft.copyWith(safeVolumeLimit: v.round())),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                '20% (Halus)',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: WakeQuestColors.inkMuted,
                ),
              ),
              BrutalTag(
                label: safeTierLabel,
                color: safeTierColor,
              ),
              const Text(
                '95% (Maks)',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: WakeQuestColors.inkMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          BrutalBox(
            color: WakeQuestColors.canvas,
            shadowOffset: const Offset(2, 2),
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _draft.gentleWakeEnabled
                      ? 'Pratinjau Kurva Gentle Wake (menuju ${_draft.safeVolumeLimit}%)'
                      : 'Pratinjau Volume Langsung (${_draft.safeVolumeLimit}%)',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: WakeQuestColors.ink,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 44,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < steps.length; i++) ...[
                        Expanded(
                          child: Container(
                            height: (steps[i] *
                                    (_draft.safeVolumeLimit / 100.0) *
                                    40)
                                .clamp(6, 40),
                            decoration: BoxDecoration(
                              color: _draft.gentleWakeEnabled
                                  ? WakeQuestColors.popLime
                                  : WakeQuestColors.popYellow,
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(
                                color: WakeQuestColors.ink,
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                        if (i < steps.length - 1) const SizedBox(width: 6),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPresetsCard() {
    return BrutalFolderCard(
      tabColor: WakeQuestColors.popPeach,
      tabLabel: 'PRESET CEPAT',
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          ActionChip(
            key: const ValueKey('default-prefs-preset-gentle'),
            avatar: const Icon(Icons.spa_rounded, size: 16),
            label: const Text('Lembut · 65% · 10m'),
            onPressed: () => _update(
              _draft.copyWith(
                gentleWakeEnabled: true,
                safeVolumeLimit: 65,
                defaultSnoozeMinutes: 10,
                maxSnoozeCount: 3,
              ),
            ),
          ),
          ActionChip(
            key: const ValueKey('default-prefs-preset-balanced'),
            avatar: const Icon(Icons.balance_rounded, size: 16),
            label: const Text('Seimbang · 80% · 5m'),
            onPressed: () => _update(
              _draft.copyWith(
                gentleWakeEnabled: true,
                safeVolumeLimit: 80,
                defaultSnoozeMinutes: 5,
                maxSnoozeCount: 3,
              ),
            ),
          ),
          ActionChip(
            key: const ValueKey('default-prefs-preset-strict'),
            avatar: const Icon(Icons.bolt_rounded, size: 16),
            label: const Text('Disiplin · 90% · Tanpa Snooze'),
            onPressed: () => _update(
              _draft.copyWith(
                gentleWakeEnabled: false,
                safeVolumeLimit: 90,
                defaultSnoozeMinutes: 3,
                maxSnoozeCount: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
