import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/features/routine_stats/models/routine_stats_models.dart';

enum RoutineFormAction {
  saved,
  deleted,
}

class RoutineItemFormResult {
  const RoutineItemFormResult({
    required this.action,
    required this.item,
  });

  final RoutineFormAction action;
  final RoutineChecklistItem item;
}

class RoutineActivityIconOption {
  const RoutineActivityIconOption({
    required this.label,
    required this.icon,
  });

  final String label;
  final IconData icon;
}

/// Neo-Brutalist Add & Edit form for Morning Routine activities, supporting
/// validation, quick preset ideas, duration selector, icon picker, and delete.
class RoutineItemFormSheet extends StatefulWidget {
  const RoutineItemFormSheet({
    super.key,
    this.initialItem,
    this.nextOrderIndex = 0,
    this.onSubmitted,
  });

  final RoutineChecklistItem? initialItem;
  final int nextOrderIndex;
  final ValueChanged<RoutineItemFormResult>? onSubmitted;

  static const List<RoutineActivityIconOption> iconOptions = [
    RoutineActivityIconOption(label: 'Air', icon: Icons.water_drop_rounded),
    RoutineActivityIconOption(label: 'Kasur', icon: Icons.bed_rounded),
    RoutineActivityIconOption(label: 'Olahraga', icon: Icons.self_improvement_rounded),
    RoutineActivityIconOption(label: 'Kebersihan', icon: Icons.clean_hands_rounded),
    RoutineActivityIconOption(label: 'Catatan', icon: Icons.edit_note_rounded),
    RoutineActivityIconOption(label: 'Sarapan', icon: Icons.breakfast_dining_rounded),
    RoutineActivityIconOption(label: 'Baca', icon: Icons.menu_book_rounded),
    RoutineActivityIconOption(label: 'Pagi', icon: Icons.wb_sunny_rounded),
  ];

  static const List<String> quickSuggestions = [
    'Minum air hangat',
    'Buka jendela kamar',
    'Jogging 15 menit',
    'Sarapan sehat',
    'Baca 5 halaman buku',
  ];

  static Future<RoutineItemFormResult?> show(
    BuildContext context, {
    RoutineChecklistItem? initialItem,
    int nextOrderIndex = 0,
  }) {
    return showModalBottomSheet<RoutineItemFormResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: WakeQuestColors.canvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: WakeQuestColors.ink, width: 2.2),
      ),
      builder: (_) => RoutineItemFormSheet(
        initialItem: initialItem,
        nextOrderIndex: nextOrderIndex,
      ),
    );
  }

  @override
  State<RoutineItemFormSheet> createState() => _RoutineItemFormSheetState();
}

class _RoutineItemFormSheetState extends State<RoutineItemFormSheet> {
  late TextEditingController _titleController;
  late int _durationMin;
  late IconData _selectedIcon;
  late bool _isEnabled;
  String? _errorText;

  bool get _isEditing => widget.initialItem != null;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialItem;
    _titleController = TextEditingController(text: initial?.title ?? '');
    _durationMin = initial?.durationMin ?? 5;
    _selectedIcon = initial?.icon ?? Icons.wb_sunny_rounded;
    _isEnabled = initial?.isEnabled ?? true;
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  void _save() {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _errorText = 'Nama aktivitas pagi tidak boleh kosong.');
      return;
    }

    final base = widget.initialItem;
    final item = base != null
        ? base.copyWith(
            title: title,
            durationMin: _durationMin,
            icon: _selectedIcon,
            isEnabled: _isEnabled,
          )
        : RoutineChecklistItem(
            id: DateTime.now().millisecondsSinceEpoch,
            title: title,
            orderIndex: widget.nextOrderIndex,
            durationMin: _durationMin,
            icon: _selectedIcon,
            isEnabled: _isEnabled,
          );

    final result = RoutineItemFormResult(
      action: RoutineFormAction.saved,
      item: item,
    );
    widget.onSubmitted?.call(result);
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(result);
    }
  }

  void _delete() {
    final base = widget.initialItem;
    if (base == null) return;
    final result = RoutineItemFormResult(
      action: RoutineFormAction.deleted,
      item: base,
    );
    widget.onSubmitted?.call(result);
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 14, 20, bottomInset + 24),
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
            const SizedBox(height: 14),
            Row(
              children: [
                BrutalIconSquare(
                  icon: _selectedIcon,
                  color: WakeQuestColors.popYellow,
                  size: 40,
                  iconSize: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _isEditing ? 'Ubah Aktivitas Pagi' : 'Tambah Aktivitas Pagi',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: WakeQuestColors.ink,
                    ),
                  ),
                ),
                if (_isEditing)
                  IconButton(
                    key: const ValueKey('routine-form-delete-btn'),
                    tooltip: 'Hapus Aktivitas',
                    onPressed: _delete,
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: WakeQuestColors.popPink,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              key: const ValueKey('routine-form-title-input'),
              controller: _titleController,
              onChanged: (_) {
                if (_errorText != null) setState(() => _errorText = null);
              },
              decoration: InputDecoration(
                labelText: 'Nama Aktivitas',
                hintText: 'Mis. Minum air putih atau stretching',
                errorText: _errorText,
                prefixIcon: const Icon(Icons.task_alt_rounded),
              ),
            ),
            if (!_isEditing) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final idea in RoutineItemFormSheet.quickSuggestions)
                    ActionChip(
                      label: Text(idea),
                      onPressed: () {
                        setState(() {
                          _titleController.text = idea;
                          _errorText = null;
                        });
                      },
                    ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Estimasi Durasi',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: WakeQuestColors.ink,
                  ),
                ),
                BrutalTag(
                  label: '$_durationMin menit',
                  color: WakeQuestColors.popLime,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final mins in const [2, 3, 5, 10, 15, 20])
                  ChoiceChip(
                    key: ValueKey('routine-duration-$mins'),
                    selected: _durationMin == mins,
                    label: Text('$mins mnt'),
                    onSelected: (_) => setState(() => _durationMin = mins),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            const Text(
              'Ikon Aktivitas',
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
                for (final opt in RoutineItemFormSheet.iconOptions)
                  ChoiceChip(
                    key: ValueKey('routine-icon-${opt.label}'),
                    selected: _selectedIcon == opt.icon,
                    avatar: Icon(opt.icon, size: 16, color: WakeQuestColors.ink),
                    label: Text(opt.label),
                    onSelected: (_) => setState(() => _selectedIcon = opt.icon),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              key: const ValueKey('routine-form-enabled-switch'),
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Tampilkan di checklist harian',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                  color: WakeQuestColors.ink,
                ),
              ),
              value: _isEnabled,
              onChanged: (v) => setState(() => _isEnabled = v),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const ValueKey('routine-form-save-btn'),
                onPressed: _save,
                icon: const Icon(Icons.check_rounded, size: 18),
                label: Text(_isEditing ? 'Simpan Perubahan' : 'Tambah ke Rutinitas'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
