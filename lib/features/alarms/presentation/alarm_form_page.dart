import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/features/alarms/presentation/widgets/alarm_list_summary_strip.dart';
import 'package:wakequest/features/alarms/presentation/widgets/challenge_sequence_section.dart';
import 'package:wakequest/features/alarms/presentation/widgets/label_and_repeat_section.dart';
import 'package:wakequest/features/alarms/presentation/widgets/sound_and_vibration_section.dart';
import 'package:wakequest/features/alarms/presentation/widgets/time_and_days_picker.dart';

enum AlarmFormAction { saved, deleted }

class AlarmFormResult {
  const AlarmFormResult.saved(this.alarm) : action = AlarmFormAction.saved;
  const AlarmFormResult.deleted(this.alarm) : action = AlarmFormAction.deleted;

  final AlarmFormAction action;
  final Alarm alarm;
}

class AlarmFormPage extends StatefulWidget {
  const AlarmFormPage({
    super.key,
    this.initialAlarm,
    this.existingAlarms = const <Alarm>[],
  });

  final Alarm? initialAlarm;
  final List<Alarm> existingAlarms;

  bool get isEditing => initialAlarm != null;

  @override
  State<AlarmFormPage> createState() => _AlarmFormPageState();
}

class _AlarmFormPageState extends State<AlarmFormPage> {
  late int _hour;
  late int _minute;
  late final TextEditingController _labelController;
  late List<int> _daysOfWeek;
  late bool _repeatEnabled;
  late bool _enabled;
  late String _soundSource;
  late String? _soundUri;
  late String _vibrationPattern;
  late bool _gentleWakeEnabled;
  late int _volumeStart;
  late int _volumeMax;
  late int _snoozeDurationMin;
  late int _snoozeMax;
  late int _wakeupCheckDelayMin;
  late List<AlarmChallengeConfig> _challenges;
  late final Alarm _initialSnapshot;
  String? _daysError;
  String? _labelError;

  static const int _maxLabelLength = 60;

  @override
  void initState() {
    super.initState();
    final existing = widget.initialAlarm;
    final defaultTime = DateTime.now().add(const Duration(hours: 1));

    _hour = existing?.hour ?? defaultTime.hour;
    _minute = existing?.minute ?? 0;
    _labelController = TextEditingController(text: existing?.label ?? '');
    _daysOfWeek = List<int>.from(existing?.daysOfWeek ?? const <int>[]);
    _repeatEnabled = existing?.repeatEnabled ?? false;
    _enabled = existing?.enabled ?? true;
    _soundSource = existing?.soundSource ?? 'BUNDLED';
    _soundUri = existing?.soundUri ?? 'sunrise_chime';
    _vibrationPattern = existing?.vibrationPattern ?? 'STANDARD';
    _gentleWakeEnabled = existing?.gentleWakeEnabled ?? true;
    _volumeStart = existing?.volumeStart ?? 20;
    _volumeMax = existing?.volumeMax ?? 80;
    _snoozeDurationMin = existing?.snoozeDurationMin ?? 5;
    _snoozeMax = existing?.snoozeMax ?? 3;
    _wakeupCheckDelayMin = existing?.wakeupCheckDelayMin ?? 0;
    _challenges = List<AlarmChallengeConfig>.from(
      existing?.challenges ??
          const [
            AlarmChallengeConfig(
              id: 1,
              type: ChallengeType.math,
              difficulty: ChallengeDifficulty.easy,
              sequenceOrder: 1,
            ),
          ],
    );
    _initialSnapshot = _buildDraftAlarm();
  }

  bool get _hasUnsavedChanges {
    final current = _buildDraftAlarm();
    if (current.hour != _initialSnapshot.hour ||
        current.minute != _initialSnapshot.minute ||
        current.label != _initialSnapshot.label ||
        current.repeatEnabled != _initialSnapshot.repeatEnabled ||
        current.enabled != _initialSnapshot.enabled ||
        current.soundSource != _initialSnapshot.soundSource ||
        current.soundUri != _initialSnapshot.soundUri ||
        current.vibrationPattern != _initialSnapshot.vibrationPattern ||
        current.gentleWakeEnabled != _initialSnapshot.gentleWakeEnabled ||
        current.volumeStart != _initialSnapshot.volumeStart ||
        current.volumeMax != _initialSnapshot.volumeMax ||
        current.snoozeDurationMin != _initialSnapshot.snoozeDurationMin ||
        current.snoozeMax != _initialSnapshot.snoozeMax ||
        current.wakeupCheckDelayMin != _initialSnapshot.wakeupCheckDelayMin) {
      return true;
    }
    if (current.daysOfWeek.length != _initialSnapshot.daysOfWeek.length) {
      return true;
    }
    for (var i = 0; i < current.daysOfWeek.length; i++) {
      if (current.daysOfWeek[i] != _initialSnapshot.daysOfWeek[i]) return true;
    }
    if (current.challenges.length != _initialSnapshot.challenges.length) {
      return true;
    }
    for (var i = 0; i < current.challenges.length; i++) {
      final a = current.challenges[i];
      final b = _initialSnapshot.challenges[i];
      if (a.type != b.type ||
          a.difficulty != b.difficulty ||
          a.sequenceOrder != b.sequenceOrder) {
        return true;
      }
    }
    return false;
  }

  Future<void> _handleCancel() async {
    if (!_hasUnsavedChanges) {
      if (mounted) Navigator.of(context).pop();
      return;
    }

    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: WakeQuestColors.surfaceDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: WakeQuestColors.borderDark),
        ),
        title: const Text('Buang perubahan?'),
        content: const Text(
          'Pengaturan alarm yang kamu ubah belum disimpan. Yakin ingin keluar?',
        ),
        actions: [
          TextButton(
            key: const Key('discard-dialog-keep-editing'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Lanjut Edit'),
          ),
          FilledButton(
            key: const Key('discard-dialog-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: WakeQuestColors.emergencyRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Buang'),
          ),
        ],
      ),
    );

    if (discard == true && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    _labelController.dispose();
    super.dispose();
  }

  List<Alarm> _findNearbyAlarms(Alarm draft) {
    if (!draft.enabled) return const [];
    return widget.existingAlarms
        .where(
          (other) =>
              other.id != draft.id &&
              other.enabled &&
              AlarmListSummaryStrip.minuteDistance(other, draft) <= 10,
        )
        .toList(growable: false);
  }

  Alarm _buildDraftAlarm() {
    final now = DateTime.now();
    return Alarm(
      id: widget.initialAlarm?.id ?? 0,
      label: _labelController.text.trim(),
      hour: _hour,
      minute: _minute,
      daysOfWeek: List<int>.from(_daysOfWeek)..sort(),
      repeatEnabled: _repeatEnabled && _daysOfWeek.isNotEmpty,
      enabled: _enabled,
      soundSource: _soundSource,
      soundUri: _soundUri,
      vibrationPattern: _vibrationPattern,
      gentleWakeEnabled: _gentleWakeEnabled,
      volumeStart: _volumeStart,
      volumeMax: _volumeMax,
      snoozeDurationMin: _snoozeDurationMin,
      snoozeMax: _snoozeMax,
      wakeupCheckDelayMin: _wakeupCheckDelayMin,
      quickAlarm: false,
      challenges: List<AlarmChallengeConfig>.unmodifiable(_challenges),
      createdAt: widget.initialAlarm?.createdAt ?? now,
      updatedAt: now,
    );
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _hour, minute: _minute),
      helpText: 'Pilih Waktu Alarm',
      cancelText: 'Batal',
      confirmText: 'Pilih',
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
    if (picked != null && mounted) {
      setState(() {
        _hour = picked.hour;
        _minute = picked.minute;
      });
    }
  }

  void _toggleRepeat(bool enabled) {
    setState(() {
      _repeatEnabled = enabled;
      if (!enabled) {
        _daysError = null;
      } else if (_daysOfWeek.isEmpty) {
        _daysError =
            'Pilih minimal 1 hari aktif untuk pengulangan mingguan, atau matikan sakelar untuk alarm sekali pakai.';
      }
    });
  }

  void _applyDaysPreset(List<int> days, bool repeat) {
    setState(() {
      _daysOfWeek = List<int>.from(days)..sort();
      _repeatEnabled = repeat && _daysOfWeek.isNotEmpty;
      _daysError = null;
    });
  }

  void _toggleDay(int day) {
    setState(() {
      if (_repeatEnabled && _daysOfWeek.contains(day)) {
        _daysOfWeek.remove(day);
        if (_daysOfWeek.isEmpty) {
          _daysError =
              'Pilih minimal 1 hari aktif untuk pengulangan mingguan, atau matikan sakelar untuk alarm sekali pakai.';
        }
      } else {
        if (!_daysOfWeek.contains(day)) {
          _daysOfWeek.add(day);
          _daysOfWeek.sort();
        }
        _repeatEnabled = true;
        _daysError = null;
      }
    });
  }

  bool _validateForm() {
    String? daysError;
    String? labelError;

    if (_repeatEnabled && _daysOfWeek.isEmpty) {
      daysError =
          'Pilih minimal 1 hari aktif untuk pengulangan mingguan, atau matikan sakelar untuk alarm sekali pakai.';
    }

    if (_labelController.text.trim().length > _maxLabelLength) {
      labelError = 'Label alarm maksimal $_maxLabelLength karakter.';
    }

    setState(() {
      _daysError = daysError;
      _labelError = labelError;
    });

    return daysError == null && labelError == null;
  }

  void _save() {
    if (!_validateForm()) {
      final message = _daysError ?? _labelError ?? 'Periksa kembali input alarm.';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            behavior: SnackBarBehavior.floating,
            backgroundColor: WakeQuestColors.emergencyRed,
          ),
        );
      return;
    }
    Navigator.of(context).pop(AlarmFormResult.saved(_buildDraftAlarm()));
  }

  Future<void> _confirmDeleteAlarm() async {
    final existing = widget.initialAlarm;
    if (existing == null) return;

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
            Text('Hapus alarm ini?'),
          ],
        ),
        content: Text(
          'Alarm "${existing.displayLabel}" (${existing.formattedTime}) akan dihapus dari daftar alarm.',
        ),
        actions: [
          TextButton(
            key: const Key('form-delete-cancel'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: const Key('form-delete-confirm'),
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

    if (confirmed == true && mounted) {
      Navigator.of(context).pop(AlarmFormResult.deleted(existing));
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = _buildDraftAlarm();

    return PopScope(
      canPop: !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleCancel();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            key: const Key('alarm-form-back-button'),
            tooltip: 'Kembali',
            onPressed: _handleCancel,
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: Text(
            widget.isEditing ? 'Ubah Alarm' : 'Alarm Baru',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: TextButton(
                key: const Key('alarm-form-save-top'),
                onPressed: _save,
                child: const Text(
                  'Simpan',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: WakeQuestColors.accentSoft,
                  ),
                ),
              ),
            ),
          ],
        ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
              if (widget.isEditing) ...[
                Container(
                  key: const Key('edit-alarm-status-bar'),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: WakeQuestColors.surfaceDark,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _enabled
                          ? WakeQuestColors.accent.withValues(alpha: 0.4)
                          : WakeQuestColors.borderDark,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _enabled
                            ? Icons.notifications_active_rounded
                            : Icons.notifications_off_rounded,
                        size: 20,
                        color: _enabled
                            ? WakeQuestColors.accentSoft
                            : WakeQuestColors.textSecondaryDark,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _enabled ? 'Alarm Aktif' : 'Alarm Nonaktif',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: WakeQuestColors.textPrimaryDark,
                              ),
                            ),
                            Text(
                              _enabled
                                  ? 'Terjadwal ${draft.countdownText().toLowerCase()}'
                                  : 'Aktifkan sakelar agar alarm berbunyi',
                              style: const TextStyle(
                                fontSize: 12,
                                color: WakeQuestColors.textSecondaryDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        key: const Key('edit-alarm-top-switch'),
                        value: _enabled,
                        onChanged: (val) => setState(() => _enabled = val),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],
              // Section 1: Time Header Card
              _FormSectionCard(
                title: 'Waktu Alarm',
                icon: Icons.access_time_filled_rounded,
                child: AlarmTimePickerCard(
                  hour: _hour,
                  minute: _minute,
                  countdownLabel:
                      draft.enabled ? draft.countdownText() : 'Alarm nonaktif',
                  onChanged: (newHour, newMinute) {
                    setState(() {
                      _hour = newHour;
                      _minute = newMinute;
                    });
                  },
                  onOpenNativePicker: _pickTime,
                ),
              ),
              const SizedBox(height: 14),

              // Section 2: Label & Schedule
              _FormSectionCard(
                title: 'Label & Pengulangan',
                icon: Icons.event_repeat_rounded,
                child: LabelAndRepeatSection(
                  labelController: _labelController,
                  maxLabelLength: _maxLabelLength,
                  labelError: _labelError,
                  onLabelChanged: (value) {
                    setState(() {
                      if (_labelError != null &&
                          value.trim().length <= _maxLabelLength) {
                        _labelError = null;
                      }
                    });
                  },
                  onClearLabel: () {
                    setState(() {
                      _labelController.clear();
                      _labelError = null;
                    });
                  },
                  onSelectSuggestion: (suggestion) {
                    setState(() {
                      _labelController.text = suggestion;
                      _labelError = null;
                    });
                  },
                  daysOfWeek: _daysOfWeek,
                  repeatEnabled: _repeatEnabled,
                  summaryText: draft.daysSummary,
                  daysError: _daysError,
                  onToggleRepeat: _toggleRepeat,
                  onToggleDay: _toggleDay,
                  onApplyPreset: _applyDaysPreset,
                  enabledAfterSave: _enabled,
                  onToggleEnabledAfterSave: (val) {
                    setState(() {
                      _enabled = val;
                    });
                  },
                ),
              ),
              const SizedBox(height: 14),

              // Section 3: Ordered Challenges Picker
              _FormSectionCard(
                title: 'Tantangan Bangun Berurutan',
                icon: Icons.psychology_alt_rounded,
                child: ChallengeSequenceSection(
                  challenges: _challenges,
                  onChanged: (nextChallenges) {
                    setState(() {
                      _challenges = nextChallenges;
                    });
                  },
                ),
              ),
              const SizedBox(height: 14),

              // Section 4: Sound & Vibration
              _FormSectionCard(
                title: 'Suara & Getaran',
                icon: Icons.music_note_rounded,
                child: SoundAndVibrationSection(
                  soundSource: _soundSource,
                  soundUri: _soundUri,
                  vibrationPattern: _vibrationPattern,
                  onSoundChanged: (source, uri) {
                    setState(() {
                      _soundSource = source;
                      _soundUri = uri;
                    });
                  },
                  onVibrationChanged: (pattern) {
                    setState(() {
                      _vibrationPattern = pattern;
                    });
                  },
                ),
              ),
              const SizedBox(height: 14),

              // Section 5: Interactive Wake Controls (Gentle Wake, Smart Snooze, Wake-up Check)
              _FormSectionCard(
                title: 'Kendali Bangun',
                icon: Icons.tune_rounded,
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
                                'Gentle Wake (Volume Bertahap)',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: WakeQuestColors.textPrimaryDark,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Volume meningkat bertahap sampai batas aman',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: WakeQuestColors.textSecondaryDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          key: const Key('gentle-wake-switch'),
                          value: _gentleWakeEnabled,
                          onChanged: (val) =>
                              setState(() => _gentleWakeEnabled = val),
                        ),
                      ],
                    ),
                    if (_gentleWakeEnabled) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Text(
                            'Batas volume aman',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: WakeQuestColors.textSecondaryDark,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '$_volumeStart% → $_volumeMax%',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: WakeQuestColors.accentSoft,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        key: const Key('gentle-wake-max-slider'),
                        value: _volumeMax.toDouble(),
                        min: 40,
                        max: 100,
                        divisions: 12,
                        label: '$_volumeMax%',
                        onChanged: (val) {
                          setState(() {
                            _volumeMax = val.round();
                            if (_volumeStart > _volumeMax) {
                              _volumeStart = _volumeMax;
                            }
                          });
                        },
                      ),
                    ],
                    const Divider(height: 24),
                    const Text(
                      'Smart Snooze',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: WakeQuestColors.textPrimaryDark,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final maxCount in const [0, 1, 2, 3, 5])
                          ChoiceChip(
                            key: Key('snooze-max-$maxCount'),
                            label: Text(
                              maxCount == 0
                                  ? 'Tanpa Snooze'
                                  : 'Maks $maxCount×',
                            ),
                            selected: _snoozeMax == maxCount,
                            onSelected: (_) =>
                                setState(() => _snoozeMax = maxCount),
                          ),
                      ],
                    ),
                    if (_snoozeMax > 0) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final minutes in const [3, 5, 10, 15])
                            ChoiceChip(
                              key: Key('snooze-duration-$minutes'),
                              label: Text('$minutes menit'),
                              selected: _snoozeDurationMin == minutes,
                              onSelected: (_) =>
                                  setState(() => _snoozeDurationMin = minutes),
                            ),
                        ],
                      ),
                    ],
                    const Divider(height: 24),
                    const Text(
                      'Wake-up Check (Konfirmasi Bangun)',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: WakeQuestColors.textPrimaryDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Meminta konfirmasi beberapa menit setelah alarm mati agar tidak tidur lagi',
                      style: TextStyle(
                        fontSize: 12,
                        color: WakeQuestColors.textSecondaryDark,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final delay in const [0, 3, 5, 10])
                          ChoiceChip(
                            key: Key('wakeup-check-$delay'),
                            label: Text(
                              delay == 0 ? 'Nonaktif' : '$delay menit',
                            ),
                            selected: _wakeupCheckDelayMin == delay,
                            onSelected: (_) =>
                                setState(() => _wakeupCheckDelayMin = delay),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Section 6: Save Summary Preview
              _AlarmSaveSummaryCard(
                draft: draft,
                nearbyAlarms: _findNearbyAlarms(draft),
              ),
              if (widget.isEditing) ...[
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  key: const Key('alarm-form-delete-button'),
                  onPressed: _confirmDeleteAlarm,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: WakeQuestColors.emergencyRed,
                    side: BorderSide(
                      color:
                          WakeQuestColors.emergencyRed.withValues(alpha: 0.45),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.delete_outline_rounded, size: 19),
                  label: const Text(
                    'Hapus Alarm Ini',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          decoration: const BoxDecoration(
            color: WakeQuestColors.bgDark,
            border: Border(
              top: BorderSide(color: WakeQuestColors.borderDark),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 50,
                      child: OutlinedButton(
                        key: const Key('alarm-form-cancel-button'),
                        onPressed: _handleCancel,
                        child: const Text(
                          'Batal',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: SizedBox(
                      height: 50,
                      child: FilledButton.icon(
                        key: const Key('alarm-form-save-button'),
                        onPressed: _save,
                        icon: const Icon(Icons.check_rounded),
                        label: Text(
                          widget.isEditing
                              ? 'Simpan Perubahan'
                              : 'Simpan Alarm',
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
    );
  }
}

class _AlarmSaveSummaryCard extends StatelessWidget {
  const _AlarmSaveSummaryCard({
    required this.draft,
    this.nearbyAlarms = const <Alarm>[],
  });

  final Alarm draft;
  final List<Alarm> nearbyAlarms;

  @override
  Widget build(BuildContext context) {
    final challengeSummary = draft.challenges.isEmpty
        ? 'Tanpa tantangan'
        : draft.challenges
            .asMap()
            .entries
            .map((e) => '${e.key + 1}. ${e.value.badgeLabel}')
            .join(' → ');

    return Container(
      key: const Key('alarm-save-summary-card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: WakeQuestColors.accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: WakeQuestColors.accent.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.fact_check_outlined,
                size: 18,
                color: WakeQuestColors.accentSoft,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Ringkasan Alarm',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: WakeQuestColors.textPrimaryDark,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: draft.enabled
                      ? WakeQuestColors.successGreen.withValues(alpha: 0.18)
                      : WakeQuestColors.surfaceElevatedDark,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  draft.enabled ? 'Aktif' : 'Draf',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: draft.enabled
                        ? WakeQuestColors.successGreen
                        : WakeQuestColors.textSecondaryDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${draft.formattedTime} · ${draft.displayLabel}',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: WakeQuestColors.textPrimaryDark,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${draft.daysSummary} · ${draft.soundDisplayName} · ${draft.vibrationDisplayName}',
            style: const TextStyle(
              fontSize: 12.5,
              color: WakeQuestColors.textSecondaryDark,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Tantangan: $challengeSummary',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: WakeQuestColors.accentSoft,
            ),
          ),
          if (nearbyAlarms.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              key: const Key('form-nearby-alarm-notice'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: WakeQuestColors.warningAmber.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: WakeQuestColors.warningAmber.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.schedule_rounded,
                    size: 15,
                    color: WakeQuestColors.warningAmber,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Berdekatan dengan "${nearbyAlarms.first.displayLabel}" (${nearbyAlarms.first.formattedTime}).',
                      style: const TextStyle(
                        fontSize: 12,
                        color: WakeQuestColors.warningAmber,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FormSectionCard extends StatelessWidget {
  const _FormSectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: WakeQuestColors.surfaceDark,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: WakeQuestColors.borderDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Row(
              children: [
                Icon(icon, size: 18, color: WakeQuestColors.accentSoft),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: WakeQuestColors.textPrimaryDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}
