import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/repositories/alarm_repository.dart';
import 'package:wakequest/features/alarms/presentation/widgets/quick_duration_presets.dart';

class QuickAlarmPage extends StatefulWidget {
  const QuickAlarmPage({
    super.key,
    required this.repository,
    this.initialNow,
  });

  final AlarmRepository repository;
  final DateTime? initialNow;

  @override
  State<QuickAlarmPage> createState() => _QuickAlarmPageState();
}

class _QuickAlarmPageState extends State<QuickAlarmPage> {
  static const int _maxTotalMinutes = 23 * 60 + 59;

  int _hours = 0;
  int _minutes = 30;
  String? _selectedScenarioHint;
  bool _enableMathChallenge = true;
  final TextEditingController _labelController = TextEditingController();
  late DateTime _now;
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();
    _now = widget.initialNow ?? DateTime.now();
    if (widget.initialNow == null) {
      _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() => _now = DateTime.now());
        }
      });
    }
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _labelController.dispose();
    super.dispose();
  }

  int get _totalMinutes => _hours * 60 + _minutes;
  bool get _isDurationValid => _totalMinutes >= 1;
  DateTime get _targetTime => _now.add(Duration(minutes: _totalMinutes));

  String get _targetDayLabel {
    final target = _targetTime;
    final today = DateTime(_now.year, _now.month, _now.day);
    final tgtDay = DateTime(target.year, target.month, target.day);
    final diffDays = tgtDay.difference(today).inDays;
    if (diffDays == 0) return 'Hari ini';
    if (diffDays == 1) return 'Besok';
    return '$diffDays hari lagi';
  }

  void _setTotalMinutes(int total, {String? scenarioHint}) {
    final clamped = total.clamp(0, _maxTotalMinutes);
    HapticFeedback.selectionClick();
    setState(() {
      _hours = clamped ~/ 60;
      _minutes = clamped % 60;
      _selectedScenarioHint = scenarioHint;
    });
  }

  void _stepHours(int delta) {
    final nextHours = (_hours + delta).clamp(0, 23);
    HapticFeedback.selectionClick();
    setState(() => _hours = nextHours);
  }

  void _stepMinutes(int delta) {
    _setTotalMinutes(_totalMinutes + delta);
  }

  String _formatDuration(int minutes) {
    if (minutes <= 0) return '0 menit';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h > 0 && m > 0) return '$h jam $m menit';
    if (h > 0) return '$h jam';
    return '$m menit';
  }

  String _formatClock(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  String _formatClockWithSeconds(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    final ss = dt.second.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }

  String _formatCountdownDigital(AlarmCountdown countdown) {
    final totalHours = countdown.days * 24 + countdown.hours;
    final hh = totalHours.toString().padLeft(2, '0');
    final mm = countdown.minutes.toString().padLeft(2, '0');
    final ss = countdown.seconds.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }

  Future<void> _confirmCancelQuickAlarm(Alarm alarm) async {
    final cd = alarm.countdown(_now);
    final statusLine = cd != null
        ? 'Status: Aktif · Sisa ${_formatCountdownDigital(cd)} (berbunyi ${alarm.formattedTime})'
        : 'Status: Nonaktif (pukul ${alarm.formattedTime})';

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
              Icons.cancel_outlined,
              color: WakeQuestColors.emergencyRed,
            ),
            SizedBox(width: 10),
            Expanded(child: Text('Batalkan alarm cepat?')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Alarm cepat "${alarm.displayLabel}" akan dibatalkan dan dihapus dari daftar.',
              style: const TextStyle(height: 1.4),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: WakeQuestColors.bgDark.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: WakeQuestColors.borderDark),
              ),
              child: Text(
                statusLine,
                key: const Key('quick-cancel-status-text'),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: WakeQuestColors.accentSoft,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            key: const Key('quick-cancel-dismiss'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Kembali'),
          ),
          FilledButton(
            key: const Key('quick-cancel-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: WakeQuestColors.emergencyRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Batalkan Alarm'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      widget.repository.deleteAlarm(alarm.id);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Alarm cepat "${alarm.displayLabel}" dibatalkan'),
            behavior: SnackBarBehavior.floating,
            action: SnackBarAction(
              label: 'Urungkan',
              onPressed: () => widget.repository.restoreAlarm(alarm),
            ),
          ),
        );
    }
  }

  void _startQuickAlarm() {
    if (!_isDurationValid) return;

    final target = _targetTime;
    final rawLabel = _labelController.text.trim();
    final label = rawLabel.isNotEmpty
        ? rawLabel
        : (_selectedScenarioHint != null
            ? '$_selectedScenarioHint (${_formatDuration(_totalMinutes)})'
            : 'Quick Alarm (${_formatDuration(_totalMinutes)})');

    final created = widget.repository.addAlarm(
      Alarm(
        id: 0,
        label: label,
        hour: target.hour,
        minute: target.minute,
        daysOfWeek: const [],
        repeatEnabled: false,
        enabled: true,
        quickAlarm: true,
        gentleWakeEnabled: false,
        snoozeDurationMin: 3,
        snoozeMax: 1,
        challenges: _enableMathChallenge
            ? const [
                AlarmChallengeConfig(
                  id: 1,
                  type: ChallengeType.math,
                  difficulty: ChallengeDifficulty.easy,
                  sequenceOrder: 1,
                ),
              ]
            : const [],
        createdAt: _now,
        updatedAt: _now,
      ),
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '${created.displayLabel} dijadwalkan pukul ${created.formattedTime}',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    Navigator.of(context).pop(created);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.repository,
      builder: (context, _) {
        final existingQuickAlarms = widget.repository.alarms
            .where((a) => a.quickAlarm)
            .toList(growable: false);
        final nowClock = _formatClock(_now);
        final targetClock = _formatClock(_targetTime);

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Alarm Cepat',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Hero target clock & ring-time summary card
                    Container(
                      key: const Key('quick-alarm-hero'),
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF1F304D), Color(0xFF151F32)],
                        ),
                        border: Border.all(
                          color: _isDurationValid
                              ? WakeQuestColors.infoBlue.withValues(alpha: 0.45)
                              : WakeQuestColors.emergencyRed
                                  .withValues(alpha: 0.55),
                        ),
                      ),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: WakeQuestColors.infoBlue
                                  .withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.bolt_rounded,
                                  size: 14,
                                  color: WakeQuestColors.infoBlue,
                                ),
                                SizedBox(width: 5),
                                Text(
                                  'Ringkasan Waktu Berbunyi',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: WakeQuestColors.infoBlue,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _formatDuration(_totalMinutes),
                            key: const Key('quick-alarm-duration-display'),
                            style: const TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.8,
                              color: WakeQuestColors.textPrimaryDark,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(height: 10),
                          if (_isDurationValid) ...[
                            Row(
                              key: const Key('quick-countdown-preview'),
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _CountdownUnitPill(
                                  value: _hours.toString().padLeft(2, '0'),
                                  unit: 'Jam',
                                ),
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 6),
                                  child: Text(
                                    ':',
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                      color: WakeQuestColors.infoBlue,
                                    ),
                                  ),
                                ),
                                _CountdownUnitPill(
                                  value: _minutes.toString().padLeft(2, '0'),
                                  unit: 'Menit',
                                ),
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 6),
                                  child: Text(
                                    ':',
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                      color: WakeQuestColors.infoBlue,
                                    ),
                                  ),
                                ),
                                const _CountdownUnitPill(
                                  value: '00',
                                  unit: 'Detik',
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: WakeQuestColors.bgDark
                                    .withValues(alpha: 0.52),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: WakeQuestColors.borderDark,
                                ),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    '$nowClock → $_targetDayLabel, $targetClock',
                                    key: const Key('quick-alarm-target-clock'),
                                    style: const TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                      color: WakeQuestColors.accentSoft,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Jam sekarang ${_formatClockWithSeconds(_now)} · Perkiraan berbunyi $_targetDayLabel pukul $targetClock',
                                    key: const Key('quick-alarm-estimate-note'),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: WakeQuestColors.textSecondaryDark,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ] else
                            const Text(
                              'Durasi minimal 1 menit untuk menjadwalkan alarm.',
                              key: Key('quick-alarm-duration-error'),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: WakeQuestColors.emergencyRed,
                              ),
                            ),
                          const SizedBox(height: 10),
                          Text(
                            _enableMathChallenge
                                ? 'Sekali pakai · Dengan Math Challenge (Mudah)'
                                : 'Sekali pakai · Tanpa tantangan',
                            style: const TextStyle(
                              fontSize: 12,
                              color: WakeQuestColors.textSecondaryDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Custom Hours & Minutes Input Card
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: WakeQuestColors.surfaceDark,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: WakeQuestColors.borderDark),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Atur Durasi Manual',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: WakeQuestColors.textPrimaryDark,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: _DurationStepperBox(
                                  label: 'Jam',
                                  value: _hours.toString().padLeft(2, '0'),
                                  decKey: const Key('quick-hour-dec'),
                                  incKey: const Key('quick-hour-inc'),
                                  onDecrement: _hours > 0
                                      ? () => _stepHours(-1)
                                      : null,
                                  onIncrement: _hours < 23
                                      ? () => _stepHours(1)
                                      : null,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _DurationStepperBox(
                                  label: 'Menit',
                                  value: _minutes.toString().padLeft(2, '0'),
                                  decKey: const Key('quick-minute-dec'),
                                  incKey: const Key('quick-minute-inc'),
                                  onDecrement: _totalMinutes > 0
                                      ? () => _stepMinutes(-1)
                                      : null,
                                  onIncrement: _totalMinutes < _maxTotalMinutes
                                      ? () => _stepMinutes(1)
                                      : null,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              ActionChip(
                                key: const Key('quick-nudge-minus5'),
                                label: const Text('-5 mnt'),
                                onPressed: _totalMinutes >= 5
                                    ? () => _stepMinutes(-5)
                                    : () => _setTotalMinutes(0),
                              ),
                              ActionChip(
                                key: const Key('quick-nudge-plus5'),
                                label: const Text('+5 mnt'),
                                onPressed: () => _stepMinutes(5),
                              ),
                              ActionChip(
                                key: const Key('quick-nudge-plus15'),
                                label: const Text('+15 mnt'),
                                onPressed: () => _stepMinutes(15),
                              ),
                              ActionChip(
                                key: const Key('quick-nudge-plus30'),
                                label: const Text('+30 mnt'),
                                onPressed: () => _stepMinutes(30),
                              ),
                            ],
                          ),
                          const Divider(height: 26),
                          const Text(
                            'Preset Durasi Cepat',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: WakeQuestColors.textPrimaryDark,
                            ),
                          ),
                          const SizedBox(height: 10),
                          QuickDurationPresetGrid(
                            selectedMinutes: _totalMinutes,
                            onSelectPreset: (preset) {
                              _setTotalMinutes(
                                preset.minutes,
                                scenarioHint: preset.scenarioLabel,
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Label & quick options
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: WakeQuestColors.surfaceDark,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: WakeQuestColors.borderDark),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            key: const Key('quick-alarm-label-field'),
                            controller: _labelController,
                            textInputAction: TextInputAction.done,
                            decoration: InputDecoration(
                              labelText: 'Label opsional',
                              hintText: 'Contoh: Power Nap, Masak Air',
                              filled: true,
                              fillColor: WakeQuestColors.bgDark
                                  .withValues(alpha: 0.55),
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
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Math Challenge (Mudah)',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: WakeQuestColors.textPrimaryDark,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      'Pastikan kamu benar-benar terjaga saat alarm cepat berbunyi',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color:
                                            WakeQuestColors.textSecondaryDark,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Switch(
                                key: const Key('quick-alarm-math-switch'),
                                value: _enableMathChallenge,
                                onChanged: (val) =>
                                    setState(() => _enableMathChallenge = val),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    if (existingQuickAlarms.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      const Text(
                        'Alarm Cepat Berjalan',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: WakeQuestColors.textPrimaryDark,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final alarm in existingQuickAlarms) ...[
                        Builder(
                          builder: (context) {
                            final cd = alarm.countdown(_now);
                            return Container(
                              key: Key('existing-quick-${alarm.id}'),
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: WakeQuestColors.surfaceDark,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: alarm.enabled
                                      ? WakeQuestColors.infoBlue
                                          .withValues(alpha: 0.4)
                                      : WakeQuestColors.borderDark,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: WakeQuestColors.infoBlue
                                          .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(
                                      Icons.bolt_rounded,
                                      color: WakeQuestColors.infoBlue,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                alarm.displayLabel,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: WakeQuestColors
                                                      .textPrimaryDark,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 7,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: alarm.enabled
                                                    ? WakeQuestColors
                                                        .successGreen
                                                        .withValues(alpha: 0.16)
                                                    : WakeQuestColors
                                                        .surfaceElevatedDark,
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                alarm.enabled
                                                    ? 'Aktif'
                                                    : 'Nonaktif',
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: alarm.enabled
                                                      ? WakeQuestColors
                                                          .successGreen
                                                      : WakeQuestColors
                                                          .textSecondaryDark,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          cd != null
                                              ? 'Sisa ${_formatCountdownDigital(cd)} · Berbunyi ${alarm.formattedTime}'
                                              : 'Nonaktif · Pukul ${alarm.formattedTime}',
                                          key: Key(
                                            'existing-quick-countdown-${alarm.id}',
                                          ),
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: cd != null
                                                ? WakeQuestColors.accentSoft
                                                : WakeQuestColors
                                                    .textSecondaryDark,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Switch(
                                    value: alarm.enabled,
                                    onChanged: (val) => widget.repository
                                        .toggleAlarm(alarm.id, val),
                                  ),
                                  TextButton(
                                    key: Key('delete-quick-${alarm.id}'),
                                    onPressed: () =>
                                        _confirmCancelQuickAlarm(alarm),
                                    style: TextButton.styleFrom(
                                      foregroundColor:
                                          WakeQuestColors.emergencyRed,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      minimumSize: const Size(0, 36),
                                    ),
                                    child: const Text(
                                      'Batalkan',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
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
                            key: const Key('quick-alarm-back-cancel-button'),
                            onPressed: () => Navigator.of(context).pop(),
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
                            key: const Key('quick-alarm-start-button'),
                            onPressed:
                                _isDurationValid ? _startQuickAlarm : null,
                            icon: const Icon(Icons.bolt_rounded),
                            label: Text(
                              _isDurationValid
                                  ? 'Mulai ($targetClock)'
                                  : 'Min 1 Menit',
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
        );
      },
    );
  }
}

class _CountdownUnitPill extends StatelessWidget {
  const _CountdownUnitPill({
    required this.value,
    required this.unit,
  });

  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 68,
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
      decoration: BoxDecoration(
        color: WakeQuestColors.bgDark.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: WakeQuestColors.borderDark),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: WakeQuestColors.textPrimaryDark,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            unit,
            style: const TextStyle(
              fontSize: 10.5,
              color: WakeQuestColors.textSecondaryDark,
            ),
          ),
        ],
      ),
    );
  }
}

class _DurationStepperBox extends StatelessWidget {
  const _DurationStepperBox({
    required this.label,
    required this.value,
    required this.decKey,
    required this.incKey,
    required this.onDecrement,
    required this.onIncrement,
  });

  final String label;
  final String value;
  final Key decKey;
  final Key incKey;
  final VoidCallback? onDecrement;
  final VoidCallback? onIncrement;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: WakeQuestColors.bgDark.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: WakeQuestColors.borderDark),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              color: WakeQuestColors.textSecondaryDark,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                key: decKey,
                onPressed: onDecrement,
                tooltip: 'Kurangi $label',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.remove_circle_outline_rounded),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: WakeQuestColors.textPrimaryDark,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              IconButton(
                key: incKey,
                onPressed: onIncrement,
                tooltip: 'Tambah $label',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.add_circle_outline_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
