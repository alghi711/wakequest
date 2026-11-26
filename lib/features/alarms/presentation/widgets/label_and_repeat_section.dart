import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/features/alarms/presentation/widgets/time_and_days_picker.dart';

class LabelAndRepeatSection extends StatelessWidget {
  const LabelAndRepeatSection({
    super.key,
    required this.labelController,
    required this.maxLabelLength,
    required this.labelError,
    required this.onLabelChanged,
    required this.onClearLabel,
    required this.onSelectSuggestion,
    required this.daysOfWeek,
    required this.repeatEnabled,
    required this.summaryText,
    required this.daysError,
    required this.onToggleRepeat,
    required this.onToggleDay,
    required this.onApplyPreset,
    required this.enabledAfterSave,
    required this.onToggleEnabledAfterSave,
  });

  final TextEditingController labelController;
  final int maxLabelLength;
  final String? labelError;
  final ValueChanged<String> onLabelChanged;
  final VoidCallback onClearLabel;
  final ValueChanged<String> onSelectSuggestion;
  final List<int> daysOfWeek;
  final bool repeatEnabled;
  final String summaryText;
  final String? daysError;
  final ValueChanged<bool> onToggleRepeat;
  final ValueChanged<int> onToggleDay;
  final void Function(List<int> days, bool repeat) onApplyPreset;
  final bool enabledAfterSave;
  final ValueChanged<bool> onToggleEnabledAfterSave;

  static const List<String> _suggestions = [
    'Bangun Pagi',
    'Olahraga',
    'Berangkat Kerja',
    'Minum Obat',
    'Belajar',
  ];

  @override
  Widget build(BuildContext context) {
    final currentLen = labelController.text.trim().length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          key: const Key('alarm-form-label-field'),
          controller: labelController,
          textInputAction: TextInputAction.done,
          onChanged: onLabelChanged,
          decoration: InputDecoration(
            labelText: 'Label alarm',
            hintText: 'Contoh: Bangun Pagi & Olahraga',
            errorText: labelError,
            helperText: '$currentLen/$maxLabelLength karakter',
            helperStyle: const TextStyle(
              fontSize: 11.5,
              color: WakeQuestColors.textSecondaryDark,
            ),
            suffixIcon: labelController.text.isNotEmpty
                ? IconButton(
                    key: const Key('alarm-form-clear-label'),
                    tooltip: 'Hapus label',
                    onPressed: onClearLabel,
                    icon: const Icon(Icons.close_rounded, size: 18),
                  )
                : null,
            filled: true,
            fillColor: WakeQuestColors.bgDark.withValues(alpha: 0.55),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: WakeQuestColors.borderDark),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: WakeQuestColors.borderDark),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: WakeQuestColors.accent),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final suggestion in _suggestions)
              ActionChip(
                key: Key('label-suggestion-$suggestion'),
                label: Text(
                  suggestion,
                  style: const TextStyle(fontSize: 11.5),
                ),
                onPressed: () => onSelectSuggestion(suggestion),
              ),
          ],
        ),
        const Divider(height: 28),
        ActiveDaysPicker(
          daysOfWeek: daysOfWeek,
          repeatEnabled: repeatEnabled,
          summaryText: summaryText,
          errorText: daysError,
          onToggleRepeat: onToggleRepeat,
          onToggleDay: onToggleDay,
          onApplyPreset: onApplyPreset,
        ),
        const Divider(height: 28),
        Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Aktifkan alarm saat disimpan',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: WakeQuestColors.textPrimaryDark,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Matikan jika hanya ingin menyimpan sebagai draf',
                    style: TextStyle(
                      fontSize: 12,
                      color: WakeQuestColors.textSecondaryDark,
                    ),
                  ),
                ],
              ),
            ),
            Switch(
              key: const Key('alarm-form-enabled-switch'),
              value: enabledAfterSave,
              onChanged: onToggleEnabledAfterSave,
            ),
          ],
        ),
      ],
    );
  }
}
