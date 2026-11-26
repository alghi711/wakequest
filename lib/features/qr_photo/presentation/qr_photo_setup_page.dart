import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/features/qr_photo/models/qr_photo_config.dart';
import 'package:wakequest/features/qr_photo/presentation/qr_register_scan_page.dart';

/// Neo-Brutalist Pop configuration hub for QR Code & Local Photo Recognition
/// wake-up challenges, running 100% offline with camera permission & fallback controls.
class QrPhotoSetupPage extends StatefulWidget {
  const QrPhotoSetupPage({
    super.key,
    this.initialTab = QrPhotoTab.qr,
    this.initialQrTarget,
    this.initialPhotoTarget,
    this.initialCameraGranted = true,
    this.initialFallbackType = ChallengeType.math,
    this.onSaved,
    this.onOpenQrScanner,
    this.onOpenPhotoTester,
  });

  final QrPhotoTab initialTab;
  final QrTargetDraft? initialQrTarget;
  final PhotoTargetDraft? initialPhotoTarget;
  final bool initialCameraGranted;
  final ChallengeType initialFallbackType;
  final ValueChanged<QrPhotoSetupResult>? onSaved;
  final Future<QrTargetDraft?> Function(QrTargetDraft? current)? onOpenQrScanner;
  final Future<bool?> Function(PhotoTargetDraft target)? onOpenPhotoTester;

  @override
  State<QrPhotoSetupPage> createState() => _QrPhotoSetupPageState();
}

class _QrPhotoSetupPageState extends State<QrPhotoSetupPage> {
  late QrPhotoTab _activeTab;
  QrTargetDraft? _qrTarget;
  late PhotoTargetDraft _photoTarget;
  late bool _cameraGranted;
  late ChallengeType _fallbackType;
  late TextEditingController _qrLabelController;
  late TextEditingController _qrValueController;

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab;
    _qrTarget = widget.initialQrTarget;
    _photoTarget = widget.initialPhotoTarget ?? PhotoTargetDraft.defaultTarget();
    _cameraGranted = widget.initialCameraGranted;
    _fallbackType = widget.initialFallbackType;
    _qrLabelController = TextEditingController(text: _qrTarget?.label ?? '');
    _qrValueController = TextEditingController(text: _qrTarget?.qrValue ?? '');
  }

  @override
  void dispose() {
    _qrLabelController.dispose();
    _qrValueController.dispose();
    super.dispose();
  }

  void _applyQrTemplate(QrTargetDraft template) {
    setState(() {
      _qrTarget = template.copyWith(registeredAt: DateTime.now());
      _qrLabelController.text = template.label;
      _qrValueController.text = template.qrValue;
    });
  }

  void _syncManualQr() {
    final val = _qrValueController.text.trim();
    final label = _qrLabelController.text.trim();
    setState(() {
      if (val.isEmpty) {
        _qrTarget = null;
      } else {
        _qrTarget = QrTargetDraft(
          id: _qrTarget?.id ?? 0,
          label: label.isEmpty ? 'QR Pribadi' : label,
          qrValue: val,
          registeredAt: DateTime.now(),
        );
      }
    });
  }

  Future<void> _handleScanOrRegisterQr() async {
    if (widget.onOpenQrScanner != null) {
      final scanned = await widget.onOpenQrScanner!(_qrTarget);
      if (scanned != null && mounted) {
        setState(() {
          _qrTarget = scanned;
          _qrLabelController.text = scanned.label;
          _qrValueController.text = scanned.qrValue;
        });
      }
      return;
    }
    final scanned = await Navigator.of(context).push<QrTargetDraft>(
      MaterialPageRoute(
        builder: (_) => QrRegisterScanPage(
          initialTarget: _qrTarget,
          cameraPermissionGranted: _cameraGranted,
        ),
      ),
    );
    if (scanned != null && mounted) {
      setState(() {
        _qrTarget = scanned;
        _qrLabelController.text = scanned.label;
        _qrValueController.text = scanned.qrValue;
      });
    }
  }

  Future<void> _handleTestPhotoRecognition() async {
    if (widget.onOpenPhotoTester != null) {
      await widget.onOpenPhotoTester!(_photoTarget);
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Uji coba deteksi lokal siap untuk "${_photoTarget.displayName}" (ambang ${_photoTarget.confidencePercent}%).',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  void _saveAndClose() {
    if (_qrValueController.text.trim().isNotEmpty) {
      _syncManualQr();
    }
    final result = QrPhotoSetupResult(
      activeTab: _activeTab,
      qrTarget: _qrTarget,
      photoTarget: _photoTarget,
      fallbackType: _fallbackType,
      cameraPermissionGranted: _cameraGranted,
    );
    widget.onSaved?.call(result);
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canSave = _activeTab == QrPhotoTab.photo ||
        (_qrTarget != null && _qrTarget!.isValid) ||
        _qrValueController.text.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: WakeQuestColors.canvas,
      appBar: AppBar(
        title: const Text('Tantangan QR & Foto'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: BrutalTag(
                label: '100% OFFLINE',
                color: WakeQuestColors.popLime,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
          children: [
            _buildModeSwitcher(),
            const SizedBox(height: 16),
            _buildCameraStatusCard(),
            const SizedBox(height: 16),
            if (_activeTab == QrPhotoTab.qr)
              _buildQrSetupSection()
            else
              _buildPhotoSetupSection(),
            const SizedBox(height: 16),
            _buildFallbackSection(),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
          decoration: const BoxDecoration(
            color: WakeQuestColors.canvas,
            border: Border(
              top: BorderSide(color: WakeQuestColors.ink, width: 2),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _activeTab == QrPhotoTab.qr
                          ? (_qrTarget?.displayLabel ?? 'QR belum terdaftar')
                          : 'Target: ${_photoTarget.displayName}',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        color: WakeQuestColors.ink,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Fallback: ${_fallbackType.label} · Emergency Stop aktif',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: WakeQuestColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                key: const ValueKey('qr-photo-save-btn'),
                onPressed: canSave ? _saveAndClose : null,
                icon: const Icon(Icons.check_rounded, size: 18),
                label: const Text('Simpan'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModeSwitcher() {
    return Row(
      children: [
        Expanded(
          child: BrutalBox(
            key: const ValueKey('tab-qr-challenge'),
            color: _activeTab == QrPhotoTab.qr
                ? WakeQuestColors.popGreen
                : WakeQuestColors.card,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
            shadowOffset: _activeTab == QrPhotoTab.qr
                ? const Offset(4, 4)
                : const Offset(2, 2),
            onTap: () => setState(() => _activeTab = QrPhotoTab.qr),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                Icon(Icons.qr_code_scanner_rounded,
                    size: 19, color: WakeQuestColors.ink),
                SizedBox(width: 8),
                Text(
                  'QR Code',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                    color: WakeQuestColors.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: BrutalBox(
            key: const ValueKey('tab-photo-challenge'),
            color: _activeTab == QrPhotoTab.photo
                ? WakeQuestColors.popPink
                : WakeQuestColors.card,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
            shadowOffset: _activeTab == QrPhotoTab.photo
                ? const Offset(4, 4)
                : const Offset(2, 2),
            onTap: () => setState(() => _activeTab = QrPhotoTab.photo),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                Icon(Icons.photo_camera_rounded,
                    size: 19, color: WakeQuestColors.ink),
                SizedBox(width: 8),
                Text(
                  'Foto Objek',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                    color: WakeQuestColors.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCameraStatusCard() {
    return BrutalBox(
      color: _cameraGranted
          ? WakeQuestColors.surfaceTint
          : WakeQuestColors.popPeach,
      padding: const EdgeInsets.all(14),
      shadowOffset: const Offset(3, 3),
      child: Row(
        children: [
          BrutalIconSquare(
            icon: _cameraGranted
                ? Icons.videocam_rounded
                : Icons.no_photography_rounded,
            color: _cameraGranted
                ? WakeQuestColors.popGreen
                : WakeQuestColors.popPink,
            size: 40,
            iconSize: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _cameraGranted
                      ? 'Izin Kamera Aktif · Pemrosesan Lokal'
                      : 'Izin Kamera Belum Aktif',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13.5,
                    color: WakeQuestColors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _cameraGranted
                      ? 'Foto dan pemindaian QR diproses langsung di perangkat tanpa upload internet.'
                      : 'Aktifkan izin kamera untuk QR & Foto, atau gunakan tantangan fallback.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: WakeQuestColors.inkMuted,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            key: const ValueKey('toggle-camera-permission-btn'),
            onPressed: () => setState(() => _cameraGranted = !_cameraGranted),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            ),
            child: Text(_cameraGranted ? 'Simulasi Tolak' : 'Aktifkan'),
          ),
        ],
      ),
    );
  }

  Widget _buildQrSetupSection() {
    final hasQr = _qrTarget != null && _qrTarget!.isValid;
    return BrutalFolderCard(
      tabColor: WakeQuestColors.popGreen,
      tabLabel: 'QR TARGET',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const BrutalIconSquare(
                icon: Icons.qr_code_2_rounded,
                color: WakeQuestColors.popGreen,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasQr ? _qrTarget!.displayLabel : 'Belum Ada QR Terdaftar',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: WakeQuestColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hasQr
                          ? 'Kode: ${_qrTarget!.maskedPreview}'
                          : 'Daftarkan QR di ruangan lain agar kamu bangun dan berjalan.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: WakeQuestColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            key: const ValueKey('qr-label-input'),
            controller: _qrLabelController,
            onChanged: (_) => _syncManualQr(),
            decoration: const InputDecoration(
              labelText: 'Nama Lokasi QR (mis. Kamar Mandi)',
              prefixIcon: Icon(Icons.place_rounded),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const ValueKey('qr-value-input'),
            controller: _qrValueController,
            onChanged: (_) => _syncManualQr(),
            decoration: const InputDecoration(
              labelText: 'Nilai / Payload QR Code',
              prefixIcon: Icon(Icons.qr_code_rounded),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Preset Cepat Uji Coba:',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: WakeQuestColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final preset in QrTargetDraft.sampleTemplates)
                ActionChip(
                  key: ValueKey('qr-preset-${preset.id}'),
                  avatar: const Icon(Icons.qr_code_rounded, size: 16),
                  label: Text(preset.label),
                  onPressed: () => _applyQrTemplate(preset),
                ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const ValueKey('qr-open-scanner-btn'),
              onPressed: _cameraGranted ? _handleScanOrRegisterQr : null,
              icon: const Icon(Icons.qr_code_scanner_rounded),
              label: Text(hasQr ? 'Pindai Ulang QR Code' : 'Pindai & Daftarkan QR'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoSetupSection() {
    return BrutalFolderCard(
      tabColor: WakeQuestColors.popPink,
      tabLabel: 'FOTO OBJEK LOKAL',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Pilih Objek Target',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: WakeQuestColors.ink,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Pengenalan objek berjalan offline memakai model lokal (ML Kit / TFLite).',
            style: TextStyle(
              fontSize: 12,
              color: WakeQuestColors.inkMuted,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final option in PhotoTargetDraft.offlineCatalog)
                ChoiceChip(
                  key: ValueKey('photo-option-${option.targetLabel}'),
                  selected: _photoTarget.targetLabel == option.targetLabel,
                  avatar: Icon(option.icon, size: 16, color: WakeQuestColors.ink),
                  label: Text(option.displayName),
                  onSelected: (_) {
                    setState(() {
                      _photoTarget = _photoTarget.copyWith(
                        targetLabel: option.targetLabel,
                        displayName: option.displayName,
                      );
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Ambang Akurasi Deteksi',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: WakeQuestColors.ink,
                ),
              ),
              BrutalTag(
                label: '${_photoTarget.confidencePercent}%',
                color: WakeQuestColors.popYellow,
              ),
            ],
          ),
          Slider(
            key: const ValueKey('photo-confidence-slider'),
            value: _photoTarget.confidenceThreshold,
            min: 0.5,
            max: 0.9,
            divisions: 8,
            label: '${_photoTarget.confidencePercent}%',
            onChanged: (value) {
              setState(() {
                _photoTarget = _photoTarget.copyWith(confidenceThreshold: value);
              });
            },
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const ValueKey('photo-test-recognition-btn'),
              onPressed: _cameraGranted ? _handleTestPhotoRecognition : null,
              icon: const Icon(Icons.camera_alt_rounded),
              label: Text('Uji Deteksi "${_photoTarget.displayName}"'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFallbackSection() {
    const fallbackChoices = [
      ChallengeType.math,
      ChallengeType.memory,
      ChallengeType.typing,
    ];
    return BrutalFolderCard(
      tabColor: WakeQuestColors.popYellow,
      tabLabel: 'FALLBACK AMAN',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Tantangan Pengganti Jika Kamera Bermasalah',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: WakeQuestColors.ink,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Dipakai otomatis jika izin kamera dicabut, pencahayaan terlalu gelap, atau QR rusak.',
            style: TextStyle(
              fontSize: 12,
              color: WakeQuestColors.inkMuted,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final type in fallbackChoices)
                ChoiceChip(
                  key: ValueKey('fallback-choice-${type.code}'),
                  selected: _fallbackType == type,
                  avatar: Icon(type.icon, size: 16, color: WakeQuestColors.ink),
                  label: Text(type.label),
                  onSelected: (_) => setState(() => _fallbackType = type),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
