import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/features/qr_photo/models/qr_photo_config.dart';

/// Displays all locally registered QR targets (pre-populated with mock samples
/// in frontend-first mode) with select, add, and delete-with-undo interactions.
class RegisteredQrListPage extends StatefulWidget {
  const RegisteredQrListPage({
    super.key,
    this.initialItems,
    this.selectedQrId,
    this.onSelected,
  });

  final List<QrTargetDraft>? initialItems;
  final int? selectedQrId;
  final ValueChanged<QrTargetDraft>? onSelected;

  @override
  State<RegisteredQrListPage> createState() => _RegisteredQrListPageState();
}

class _RegisteredQrListPageState extends State<RegisteredQrListPage> {
  late List<QrTargetDraft> _items;
  int? _selectedId;
  int _nextId = 10;

  @override
  void initState() {
    super.initState();
    _items = List<QrTargetDraft>.from(
      widget.initialItems ?? QrTargetDraft.sampleTemplates,
    );
    _selectedId = widget.selectedQrId ?? (_items.isNotEmpty ? _items.first.id : null);
    for (final item in _items) {
      if (item.id >= _nextId) _nextId = item.id + 1;
    }
  }

  void _selectTarget(QrTargetDraft target) {
    setState(() => _selectedId = target.id);
    widget.onSelected?.call(target);
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(target);
    }
  }

  void _deleteTarget(QrTargetDraft target) {
    final index = _items.indexWhere((e) => e.id == target.id);
    if (index < 0) return;
    setState(() {
      _items.removeAt(index);
      if (_selectedId == target.id) {
        _selectedId = _items.isNotEmpty ? _items.first.id : null;
      }
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('QR "${target.displayLabel}" dihapus'),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: 'Urungkan',
            onPressed: () {
              setState(() {
                _items.insert(index.clamp(0, _items.length), target);
              });
            },
          ),
        ),
      );
  }

  Future<void> _openRegisterQrSheet() async {
    final labelCtrl = TextEditingController();
    final valueCtrl = TextEditingController(
      text: 'WAKEQUEST-QR-CUSTOM-${_nextId.toString().padLeft(2, '0')}',
    );
    final hintCtrl = TextEditingController();

    final created = await showModalBottomSheet<QrTargetDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: WakeQuestColors.canvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: WakeQuestColors.ink, width: 2.2),
      ),
      builder: (sheetCtx) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(sheetCtx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Daftarkan QR Code Baru',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: WakeQuestColors.ink,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('new-qr-label-field'),
                controller: labelCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nama Lokasi (mis. Pintu Depan)',
                  prefixIcon: Icon(Icons.place_rounded),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey('new-qr-value-field'),
                controller: valueCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nilai QR Code',
                  prefixIcon: Icon(Icons.qr_code_rounded),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey('new-qr-hint-field'),
                controller: hintCtrl,
                decoration: const InputDecoration(
                  labelText: 'Catatan Lokasi (opsional)',
                  prefixIcon: Icon(Icons.notes_rounded),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const ValueKey('confirm-new-qr-btn'),
                  onPressed: () {
                    final val = valueCtrl.text.trim();
                    if (val.isEmpty) return;
                    Navigator.of(sheetCtx).pop(
                      QrTargetDraft(
                        id: _nextId++,
                        label: labelCtrl.text.trim().isEmpty
                            ? 'QR Baru'
                            : labelCtrl.text.trim(),
                        qrValue: val,
                        locationHint: hintCtrl.text.trim(),
                        registeredAt: DateTime.now(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Simpan QR ke Daftar'),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (created != null && mounted) {
      setState(() {
        _items.insert(0, created);
        _selectedId = created.id;
      });
    }
  }

  static const List<Color> _tabPalette = [
    WakeQuestColors.popGreen,
    WakeQuestColors.popYellow,
    WakeQuestColors.popSky,
    WakeQuestColors.popPurple,
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WakeQuestColors.canvas,
      appBar: AppBar(
        title: const Text('Daftar QR Terdaftar'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: BrutalTag(
                label: '${_items.length} QR',
                color: WakeQuestColors.popGreen,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: _items.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: BrutalBox(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const BrutalIconSquare(
                          icon: Icons.qr_code_2_rounded,
                          color: WakeQuestColors.popYellow,
                          size: 56,
                          iconSize: 28,
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Belum Ada QR Terdaftar',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            color: WakeQuestColors.ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Tambahkan QR di kamar mandi, dapur, atau meja kerja agar alarm memaksamu beranjak dari kasur.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: WakeQuestColors.inkMuted,
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _openRegisterQrSheet,
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Daftarkan QR Pertama'),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 96),
                itemCount: _items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 14),
                itemBuilder: (context, index) {
                  final item = _items[index];
                  final selected = item.id == _selectedId;
                  final tabColor = _tabPalette[index % _tabPalette.length];

                  return BrutalFolderCard(
                    key: ValueKey('qr-card-${item.id}'),
                    tabColor: tabColor,
                    tabLabel: selected ? 'DIPAKAI ALARM' : 'QR LOKAL',
                    onTap: () => _selectTarget(item),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            BrutalIconSquare(
                              icon: Icons.qr_code_2_rounded,
                              color: tabColor,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.displayLabel,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                      color: WakeQuestColors.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    item.maskedPreview,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontFamily: 'monospace',
                                      fontWeight: FontWeight.w700,
                                      color: WakeQuestColors.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              key: ValueKey('delete-qr-${item.id}'),
                              tooltip: 'Hapus QR',
                              onPressed: () => _deleteTarget(item),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: WakeQuestColors.ink,
                              ),
                            ),
                          ],
                        ),
                        if (item.locationHint.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          BrutalTag(
                            icon: Icons.place_rounded,
                            label: item.locationHint,
                            color: WakeQuestColors.surfaceTint,
                          ),
                        ],
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            key: ValueKey('select-qr-${item.id}'),
                            onPressed: () => _selectTarget(item),
                            icon: Icon(
                              selected
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              size: 18,
                            ),
                            label: Text(
                              selected ? 'Target Aktif' : 'Pilih QR Ini',
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('add-qr-fab'),
        onPressed: _openRegisterQrSheet,
        icon: const Icon(Icons.qr_code_scanner_rounded),
        label: const Text('Tambah QR'),
      ),
    );
  }
}
