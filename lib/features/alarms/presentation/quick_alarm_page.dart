import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/repositories/alarm_repository.dart';

class QuickAlarmPage extends StatefulWidget {
  const QuickAlarmPage({
    super.key,
    required this.repository,
  });

  final AlarmRepository repository;

  @override
  State<QuickAlarmPage> createState() => _QuickAlarmPageState();
}

class _QuickAlarmPageState extends State<QuickAlarmPage> {
  static const List<int> _presetMinutes = [5, 10, 15, 20, 30, 45, 60, 90, 120];

  int _selectedMinutes = 30;
  bool _enableMathChallenge = true;
  final TextEditingController _labelController = TextEditingController();
  DateTime _now = DateTime.now();
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _now = DateTime.now());
      }
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _labelController.dispose();
    super.dispose();
  }

  DateTime get _targetTime => _now.add(Duration(minutes: _selectedMinutes));

  String _formatDuration(int minutes) {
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

  void _startQuickAlarm() {
    final target = _targetTime;
    final rawLabel = _labelController.text.trim();
    final label = rawLabel.isNotEmpty
        ? rawLabel
        : 'Quick Alarm (${_formatDuration(_selectedMinutes)})';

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
                    // Hero target clock preview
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
                          color:
                              WakeQuestColors.infoBlue.withValues(alpha: 0.45),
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
                                  'Bangunkan saya dalam',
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
                            _formatDuration(_selectedMinutes),
                            key: const Key('quick-alarm-duration-display'),
                            style: const TextStyle(
                              fontSize: 38,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1.0,
                              color: WakeQuestColors.textPrimaryDark,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Berbunyi pukul $targetClock (sekali pakai)',
                            key: const Key('quick-alarm-target-clock'),
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: WakeQuestColors.accentSoft,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Duration presets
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
                            'Pilih Durasi Cepat',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: WakeQuestColors.textPrimaryDark,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final mins in _presetMinutes)
                                ChoiceChip(
                                  key: Key('quick-preset-$mins'),
                                  label: Text(_formatDuration(mins)),
                                  selected: _selectedMinutes == mins,
                                  onSelected: (_) {
                                    setState(() => _selectedMinutes = mins);
                                  },
                                ),
                            ],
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
                        'Alarm Cepat Tersimpan',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: WakeQuestColors.textPrimaryDark,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final alarm in existingQuickAlarms) ...[
                        Container(
                          key: Key('existing-quick-${alarm.id}'),
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: WakeQuestColors.surfaceDark,
                            borderRadius: BorderRadius.circular(16),
                            border:
                                Border.all(color: WakeQuestColors.borderDark),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.bolt_rounded,
                                color: WakeQuestColors.infoBlue,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      alarm.displayLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: WakeQuestColors.textPrimaryDark,
                                      ),
                                    ),
                                    Text(
                                      '${alarm.formattedTime} · ${alarm.enabled ? alarm.countdownText(_now) : 'Nonaktif'}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color:
                                            WakeQuestColors.textSecondaryDark,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Switch(
                                value: alarm.enabled,
                                onChanged: (val) =>
                                    widget.repository.toggleAlarm(alarm.id, val),
                              ),
                            ],
                          ),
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
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton.icon(
                      key: const Key('quick-alarm-start-button'),
                      onPressed: _startQuickAlarm,
                      icon: const Icon(Icons.bolt_rounded),
                      label: Text(
                        'Mulai Quick Alarm ($targetClock)',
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
      },
    );
  }
}
