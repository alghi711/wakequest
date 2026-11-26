import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/models/alarm.dart';

class AlarmTimePickerCard extends StatelessWidget {
  const AlarmTimePickerCard({
    super.key,
    required this.hour,
    required this.minute,
    required this.countdownLabel,
    required this.onChanged,
    required this.onOpenNativePicker,
  });

  final int hour;
  final int minute;
  final String countdownLabel;
  final void Function(int hour, int minute) onChanged;
  final VoidCallback onOpenNativePicker;

  static const List<(int, int)> _quickTimes = [
    (5, 0),
    (5, 30),
    (6, 0),
    (6, 30),
    (7, 0),
  ];

  void _stepHour(int delta) {
    HapticFeedback.selectionClick();
    final next = (hour + delta) % 24;
    onChanged(next < 0 ? next + 24 : next, minute);
  }

  void _stepMinute(int delta) {
    HapticFeedback.selectionClick();
    final next = (minute + delta) % 60;
    onChanged(hour, next < 0 ? next + 60 : next);
  }

  @override
  Widget build(BuildContext context) {
    final hh = hour.toString().padLeft(2, '0');
    final mm = minute.toString().padLeft(2, '0');

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
          decoration: BoxDecoration(
            color: WakeQuestColors.bgDark.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: WakeQuestColors.accent.withValues(alpha: 0.35),
            ),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _TimeSpinnerColumn(
                    label: 'Jam',
                    value: hh,
                    incrementKey: const Key('time-hour-inc'),
                    decrementKey: const Key('time-hour-dec'),
                    onIncrement: () => _stepHour(1),
                    onDecrement: () => _stepHour(-1),
                    onTapValue: onOpenNativePicker,
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      ':',
                      style: TextStyle(
                        fontSize: 44,
                        fontWeight: FontWeight.w700,
                        color: WakeQuestColors.accentSoft,
                      ),
                    ),
                  ),
                  _TimeSpinnerColumn(
                    label: 'Menit',
                    value: mm,
                    incrementKey: const Key('time-minute-inc'),
                    decrementKey: const Key('time-minute-dec'),
                    onIncrement: () => _stepMinute(1),
                    onDecrement: () => _stepMinute(-1),
                    onTapValue: onOpenNativePicker,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextButton.icon(
                key: const Key('alarm-form-time-button'),
                onPressed: onOpenNativePicker,
                icon: const Icon(Icons.schedule_rounded, size: 16),
                label: Text(
                  '$countdownLabel · Buka pemilih jam',
                  key: const Key('alarm-form-time-display'),
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final preset in _quickTimes)
              ActionChip(
                key: Key(
                  'time-preset-${preset.$1.toString().padLeft(2, '0')}${preset.$2.toString().padLeft(2, '0')}',
                ),
                label: Text(
                  '${preset.$1.toString().padLeft(2, '0')}:${preset.$2.toString().padLeft(2, '0')}',
                  style: TextStyle(
                    fontFeatures: const [FontFeature.tabularFigures()],
                    fontWeight: hour == preset.$1 && minute == preset.$2
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: hour == preset.$1 && minute == preset.$2
                        ? WakeQuestColors.accentSoft
                        : WakeQuestColors.textPrimaryDark,
                  ),
                ),
                onPressed: () => onChanged(preset.$1, preset.$2),
              ),
          ],
        ),
      ],
    );
  }
}

class _TimeSpinnerColumn extends StatelessWidget {
  const _TimeSpinnerColumn({
    required this.label,
    required this.value,
    required this.incrementKey,
    required this.decrementKey,
    required this.onIncrement,
    required this.onDecrement,
    required this.onTapValue,
  });

  final String label;
  final String value;
  final Key incrementKey;
  final Key decrementKey;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final VoidCallback onTapValue;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        IconButton(
          key: incrementKey,
          onPressed: onIncrement,
          tooltip: 'Tambah $label',
          icon: const Icon(
            Icons.keyboard_arrow_up_rounded,
            size: 30,
            color: WakeQuestColors.textSecondaryDark,
          ),
        ),
        Semantics(
          button: true,
          excludeSemantics: true,
          label: '$label saat ini $value, ketuk untuk buka pemilih jam',
          child: InkWell(
            onTap: onTapValue,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              constraints: const BoxConstraints(minWidth: 86, minHeight: 56),
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: WakeQuestColors.surfaceDark,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: WakeQuestColors.borderDark),
              ),
              child: Text(
                value,
                style: const TextStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.w700,
                  height: 1.05,
                  color: WakeQuestColors.textPrimaryDark,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ),
        IconButton(
          key: decrementKey,
          onPressed: onDecrement,
          tooltip: 'Kurangi $label',
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 30,
            color: WakeQuestColors.textSecondaryDark,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: WakeQuestColors.textSecondaryDark,
          ),
        ),
      ],
    );
  }
}

class ActiveDaysPicker extends StatelessWidget {
  const ActiveDaysPicker({
    super.key,
    required this.daysOfWeek,
    required this.repeatEnabled,
    required this.summaryText,
    required this.onToggleRepeat,
    required this.onToggleDay,
    required this.onApplyPreset,
    this.errorText,
  });

  final List<int> daysOfWeek;
  final bool repeatEnabled;
  final String summaryText;
  final ValueChanged<bool> onToggleRepeat;
  final ValueChanged<int> onToggleDay;
  final void Function(List<int> days, bool repeat) onApplyPreset;
  final String? errorText;

  bool _matchesDays(List<int> target) {
    if (!repeatEnabled) return target.isEmpty;
    if (daysOfWeek.length != target.length) return false;
    final set = daysOfWeek.toSet();
    return target.every(set.contains);
  }

  static const Map<int, String> _fullDayNames = {
    1: 'Senin',
    2: 'Selasa',
    3: 'Rabu',
    4: 'Kamis',
    5: 'Jumat',
    6: 'Sabtu',
    7: 'Minggu',
  };

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ulangi mingguan',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: WakeQuestColors.textPrimaryDark,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Pilih hari aktif atau biarkan nonaktif untuk sekali pakai',
                    style: TextStyle(
                      fontSize: 12,
                      color: WakeQuestColors.textSecondaryDark,
                    ),
                  ),
                ],
              ),
            ),
            Switch(
              key: const Key('alarm-form-repeat-switch'),
              value: repeatEnabled,
              onChanged: onToggleRepeat,
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            ChoiceChip(
              key: const Key('days-preset-once'),
              label: const Text('Sekali'),
              selected: !repeatEnabled || daysOfWeek.isEmpty,
              onSelected: (_) => onApplyPreset(const [], false),
            ),
            ChoiceChip(
              key: const Key('days-preset-weekdays'),
              label: const Text('Hari Kerja'),
              selected: _matchesDays(const [1, 2, 3, 4, 5]),
              onSelected: (_) => onApplyPreset(const [1, 2, 3, 4, 5], true),
            ),
            ChoiceChip(
              key: const Key('days-preset-weekend'),
              label: const Text('Akhir Pekan'),
              selected: _matchesDays(const [6, 7]),
              onSelected: (_) => onApplyPreset(const [6, 7], true),
            ),
            ChoiceChip(
              key: const Key('days-preset-everyday'),
              label: const Text('Setiap Hari'),
              selected: _matchesDays(const [1, 2, 3, 4, 5, 6, 7]),
              onSelected: (_) =>
                  onApplyPreset(const [1, 2, 3, 4, 5, 6, 7], true),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var day = 1; day <= 7; day++)
              _DayCircleButton(
                key: Key('alarm-form-day-$day'),
                label: Alarm.dayShortLabels[day] ?? '',
                semanticLabel: 'Hari ${_fullDayNames[day] ?? ''}',
                selected: repeatEnabled && daysOfWeek.contains(day),
                onTap: () {
                  HapticFeedback.selectionClick();
                  onToggleDay(day);
                },
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (errorText != null)
          Container(
            key: const Key('days-validation-error'),
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: WakeQuestColors.emergencyRed.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: WakeQuestColors.emergencyRed.withValues(alpha: 0.45),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  size: 16,
                  color: WakeQuestColors.emergencyRed,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    errorText!,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: WakeQuestColors.emergencyRed,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          Row(
            children: [
              Icon(
                repeatEnabled
                    ? Icons.event_repeat_rounded
                    : Icons.looks_one_rounded,
                size: 15,
                color: WakeQuestColors.accentSoft,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  repeatEnabled
                      ? 'Jadwal: $summaryText'
                      : 'Jadwal: Sekali saja pada waktu berikutnya',
                  key: const Key('alarm-form-days-summary'),
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: WakeQuestColors.accentSoft,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _DayCircleButton extends StatelessWidget {
  const _DayCircleButton({
    super.key,
    required this.label,
    required this.semanticLabel,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String semanticLabel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      excludeSemantics: true,
      label: semanticLabel,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          constraints: const BoxConstraints(minWidth: 42, minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: selected
                ? WakeQuestColors.accent
                : WakeQuestColors.bgDark.withValues(alpha: 0.6),
            border: Border.all(
              color: selected
                  ? WakeQuestColors.accentSoft
                  : WakeQuestColors.borderDark,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color:
                  selected ? Colors.white : WakeQuestColors.textSecondaryDark,
            ),
          ),
        ),
      ),
    );
  }
}
