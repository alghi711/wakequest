import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/features/alarms/presentation/widgets/time_and_days_picker.dart';

class AlarmFormPage extends StatefulWidget {
  const AlarmFormPage({
    super.key,
    this.initialAlarm,
  });

  final Alarm? initialAlarm;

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
  }

  @override
  void dispose() {
    _labelController.dispose();
    super.dispose();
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
    Navigator.of(context).pop(_buildDraftAlarm());
  }

  @override
  Widget build(BuildContext context) {
    final draft = _buildDraftAlarm();

    return Scaffold(
      appBar: AppBar(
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
                title: 'Label & Hari Aktif',
                icon: Icons.event_repeat_rounded,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      key: const Key('alarm-form-label-field'),
                      controller: _labelController,
                      textInputAction: TextInputAction.done,
                      onChanged: (value) {
                        if (_labelError != null &&
                            value.trim().length <= _maxLabelLength) {
                          setState(() {
                            _labelError = null;
                          });
                        }
                      },
                      decoration: InputDecoration(
                        labelText: 'Label alarm',
                        hintText: 'Contoh: Bangun Pagi & Olahraga',
                        errorText: _labelError,
                        filled: true,
                        fillColor:
                            WakeQuestColors.bgDark.withValues(alpha: 0.55),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: WakeQuestColors.borderDark,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: WakeQuestColors.borderDark,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: WakeQuestColors.accent,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    ActiveDaysPicker(
                      daysOfWeek: _daysOfWeek,
                      repeatEnabled: _repeatEnabled,
                      summaryText: draft.daysSummary,
                      errorText: _daysError,
                      onToggleRepeat: _toggleRepeat,
                      onToggleDay: _toggleDay,
                      onApplyPreset: _applyDaysPreset,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Section 3: Challenges Summary
              _FormSectionCard(
                title: 'Tantangan Bangun',
                icon: Icons.psychology_alt_rounded,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_challenges.isEmpty)
                      const Text(
                        'Belum ada tantangan dipilih. Alarm akan berhenti langsung saat dimatikan.',
                        style: TextStyle(
                          fontSize: 13,
                          color: WakeQuestColors.textSecondaryDark,
                        ),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final ch in _challenges)
                            Chip(
                              avatar: Icon(
                                ch.type.icon,
                                size: 16,
                                color: WakeQuestColors.accentSoft,
                              ),
                              label: Text(ch.badgeLabel),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Section 4: Sound, Vibration & Wake Controls Summary
              _FormSectionCard(
                title: 'Suara, Getaran & Kendali Bangun',
                icon: Icons.tune_rounded,
                child: Column(
                  children: [
                    _SummaryInfoRow(
                      icon: Icons.music_note_rounded,
                      label: 'Suara Alarm',
                      value: draft.soundDisplayName,
                    ),
                    const Divider(height: 20),
                    _SummaryInfoRow(
                      icon: Icons.vibration_rounded,
                      label: 'Pola Getaran',
                      value: draft.vibrationDisplayName,
                    ),
                    const Divider(height: 20),
                    _SummaryInfoRow(
                      icon: Icons.volume_up_rounded,
                      label: 'Gentle Wake',
                      value: _gentleWakeEnabled
                          ? 'Aktif ($_volumeStart% → $_volumeMax%)'
                          : 'Nonaktif',
                    ),
                    const Divider(height: 20),
                    _SummaryInfoRow(
                      icon: Icons.snooze_rounded,
                      label: 'Smart Snooze',
                      value: _snoozeMax > 0
                          ? '$_snoozeDurationMin menit · Maks $_snoozeMax×'
                          : 'Nonaktif',
                    ),
                    const Divider(height: 20),
                    _SummaryInfoRow(
                      icon: Icons.verified_user_outlined,
                      label: 'Wake-up Check',
                      value: _wakeupCheckDelayMin > 0
                          ? '$_wakeupCheckDelayMin menit setelah mati'
                          : 'Nonaktif',
                    ),
                  ],
                ),
              ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton.icon(
                  key: const Key('alarm-form-save-button'),
                  onPressed: _save,
                  icon: const Icon(Icons.check_rounded),
                  label: Text(
                    widget.isEditing ? 'Simpan Perubahan' : 'Simpan Alarm',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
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
          Row(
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
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _SummaryInfoRow extends StatelessWidget {
  const _SummaryInfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 17, color: WakeQuestColors.textSecondaryDark),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13.5,
              color: WakeQuestColors.textSecondaryDark,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: WakeQuestColors.textPrimaryDark,
            ),
          ),
        ),
      ],
    );
  }
}
