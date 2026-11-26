import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/features/qr_photo/models/qr_photo_config.dart';

/// Dedicated catalog picker for selecting the local ML Kit / TFLite Photo
/// Challenge target object and tuning its confidence threshold.
class PhotoTargetPickerPage extends StatefulWidget {
  const PhotoTargetPickerPage({
    super.key,
    this.initialTarget,
    this.onPicked,
  });

  final PhotoTargetDraft? initialTarget;
  final ValueChanged<PhotoTargetDraft>? onPicked;

  @override
  State<PhotoTargetPickerPage> createState() => _PhotoTargetPickerPageState();
}

class _PhotoTargetPickerPageState extends State<PhotoTargetPickerPage> {
  late PhotoTargetDraft _selected;
  String _selectedCategory = 'Semua';
  final TextEditingController _searchController = TextEditingController();

  static const List<Color> _cardPalette = [
    WakeQuestColors.popPink,
    WakeQuestColors.popYellow,
    WakeQuestColors.popGreen,
    WakeQuestColors.popSky,
    WakeQuestColors.popPurple,
    WakeQuestColors.popLime,
    WakeQuestColors.popPeach,
  ];

  @override
  void initState() {
    super.initState();
    _selected = widget.initialTarget ?? PhotoTargetDraft.defaultTarget();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<String> get _categories {
    final cats = <String>{'Semua'};
    for (final item in PhotoTargetDraft.offlineCatalog) {
      cats.add(item.category);
    }
    return cats.toList(growable: false);
  }

  List<PhotoObjectOption> get _filteredOptions {
    final q = _searchController.text.trim().toLowerCase();
    return PhotoTargetDraft.offlineCatalog.where((opt) {
      final catMatch =
          _selectedCategory == 'Semua' || opt.category == _selectedCategory;
      final queryMatch = q.isEmpty ||
          opt.displayName.toLowerCase().contains(q) ||
          opt.category.toLowerCase().contains(q) ||
          opt.targetLabel.toLowerCase().contains(q);
      return catMatch && queryMatch;
    }).toList(growable: false);
  }

  void _confirmSelection() {
    widget.onPicked?.call(_selected);
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(_selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final options = _filteredOptions;

    return Scaffold(
      backgroundColor: WakeQuestColors.canvas,
      appBar: AppBar(
        title: const Text('Pilih Objek Target Foto'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Center(
              child: BrutalTag(
                label: 'ML LOKAL',
                color: WakeQuestColors.popPink,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
          children: [
            TextField(
              key: const ValueKey('photo-target-search-input'),
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'Cari objek (mis. sikat gigi, buku, sepatu)…',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final cat in _categories) ...[
                    ChoiceChip(
                      key: ValueKey('photo-cat-$cat'),
                      selected: _selectedCategory == cat,
                      label: Text(cat),
                      onSelected: (_) => setState(() => _selectedCategory = cat),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (options.isEmpty)
              BrutalBox(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Icon(Icons.search_off_rounded,
                        size: 36, color: WakeQuestColors.inkMuted),
                    const SizedBox(height: 8),
                    const Text(
                      'Objek tidak ditemukan di katalog offline.',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: WakeQuestColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _selectedCategory = 'Semua');
                      },
                      child: const Text('Reset Pencarian'),
                    ),
                  ],
                ),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: options.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 14,
                  mainAxisExtent: 192,
                ),
                itemBuilder: (context, index) {
                  final opt = options[index];
                  final isSelected = _selected.targetLabel == opt.targetLabel;
                  final accent = _cardPalette[index % _cardPalette.length];

                  return BrutalFolderCard(
                    key: ValueKey('photo-grid-item-${opt.targetLabel}'),
                    tabColor: isSelected ? WakeQuestColors.popYellow : accent,
                    tabLabel: isSelected ? 'TERPILIH' : opt.category.toUpperCase(),
                    tabWidth: 84,
                    padding: const EdgeInsets.all(12),
                    onTap: () {
                      setState(() {
                        _selected = _selected.copyWith(
                          targetLabel: opt.targetLabel,
                          displayName: opt.displayName,
                        );
                      });
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            BrutalIconSquare(
                              icon: opt.icon,
                              color: accent,
                              size: 40,
                              iconSize: 20,
                            ),
                            if (isSelected)
                              const Icon(
                                Icons.check_circle_rounded,
                                color: WakeQuestColors.popGreen,
                                size: 22,
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          opt.displayName,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: WakeQuestColors.ink,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          opt.tip,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: WakeQuestColors.inkMuted,
                            height: 1.3,
                          ),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  );
                },
              ),
            const SizedBox(height: 16),
            BrutalBox(
              color: WakeQuestColors.surfaceTint,
              padding: const EdgeInsets.all(14),
              shadowOffset: const Offset(3, 3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Sensitivitas Pengenalan',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 13.5,
                          color: WakeQuestColors.ink,
                        ),
                      ),
                      BrutalTag(
                        label: '${_selected.confidencePercent}%',
                        color: WakeQuestColors.popYellow,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Rekomendasi 65% agar tetap akurat meski pencahayaan kamar pagi masih redup.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: WakeQuestColors.inkMuted,
                    ),
                  ),
                  Slider(
                    key: const ValueKey('photo-picker-confidence-slider'),
                    value: _selected.confidenceThreshold,
                    min: 0.5,
                    max: 0.9,
                    divisions: 8,
                    onChanged: (v) {
                      setState(() {
                        _selected = _selected.copyWith(confidenceThreshold: v);
                      });
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
          decoration: const BoxDecoration(
            color: WakeQuestColors.canvas,
            border: Border(top: BorderSide(color: WakeQuestColors.ink, width: 2)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _selected.displayName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                        color: WakeQuestColors.ink,
                      ),
                    ),
                    Text(
                      'Ambang ${_selected.confidencePercent}% · Model offline',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: WakeQuestColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                key: const ValueKey('confirm-photo-target-btn'),
                onPressed: _confirmSelection,
                icon: const Icon(Icons.check_rounded, size: 18),
                label: const Text('Gunakan Target'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
