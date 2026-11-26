import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/features/qr_photo/models/qr_photo_config.dart';

/// Interactive 2-step QR Target registration scan flow:
/// Step 1: Camera viewfinder & QR detection (with offline simulator for web/test)
/// Step 2: Label & location confirmation returning a validated [QrTargetDraft].
class QrRegisterScanPage extends StatefulWidget {
  const QrRegisterScanPage({
    super.key,
    this.initialTarget,
    this.cameraPermissionGranted = true,
    this.onTargetRegistered,
  });

  final QrTargetDraft? initialTarget;
  final bool cameraPermissionGranted;
  final ValueChanged<QrTargetDraft>? onTargetRegistered;

  @override
  State<QrRegisterScanPage> createState() => _QrRegisterScanPageState();
}

class _QrRegisterScanPageState extends State<QrRegisterScanPage> {
  bool _torchOn = false;
  bool _cameraGranted = true;
  String? _detectedPayload;
  late TextEditingController _labelController;
  late TextEditingController _hintController;

  @override
  void initState() {
    super.initState();
    _cameraGranted = widget.cameraPermissionGranted;
    _labelController = TextEditingController(
      text: widget.initialTarget?.label ?? 'QR Kamar Mandi',
    );
    _hintController = TextEditingController(
      text: widget.initialTarget?.locationHint ?? '',
    );
  }

  @override
  void dispose() {
    _labelController.dispose();
    _hintController.dispose();
    super.dispose();
  }

  void _onQrCaptured(String rawValue, {String? suggestedLabel}) {
    final cleaned = rawValue.trim();
    if (cleaned.isEmpty) return;
    setState(() {
      _detectedPayload = cleaned;
      if (suggestedLabel != null && suggestedLabel.isNotEmpty) {
        _labelController.text = suggestedLabel;
      }
    });
  }

  void _resetScan() {
    setState(() => _detectedPayload = null);
  }

  void _confirmAndSave() {
    final payload = _detectedPayload;
    if (payload == null || payload.isEmpty) return;
    final draft = QrTargetDraft(
      id: widget.initialTarget?.id ?? DateTime.now().millisecondsSinceEpoch,
      label: _labelController.text.trim().isEmpty
          ? 'QR Terdaftar'
          : _labelController.text.trim(),
      qrValue: payload,
      locationHint: _hintController.text.trim(),
      registeredAt: DateTime.now(),
    );
    widget.onTargetRegistered?.call(draft);
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(draft);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasDetected = _detectedPayload != null;
    return Scaffold(
      backgroundColor: WakeQuestColors.canvas,
      appBar: AppBar(
        title: const Text('Pindai & Daftar QR'),
        actions: [
          if (_cameraGranted && !hasDetected)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: BrutalSquareActionButton(
                key: const ValueKey('qr-scan-torch-btn'),
                icon: _torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                color: _torchOn ? WakeQuestColors.popYellow : WakeQuestColors.card,
                tooltip: _torchOn ? 'Matikan Senter' : 'Nyalakan Senter',
                size: 38,
                onTap: () => setState(() => _torchOn = !_torchOn),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
          children: [
            _buildStepIndicator(hasDetected),
            const SizedBox(height: 16),
            if (!_cameraGranted)
              _buildPermissionBlockedCard()
            else if (!hasDetected)
              _buildViewfinderStage()
            else
              _buildConfirmStage(),
          ],
        ),
      ),
    );
  }

  Widget _buildStepIndicator(bool hasDetected) {
    return Row(
      children: [
        Expanded(
          child: BrutalBox(
            color: !hasDetected ? WakeQuestColors.popYellow : WakeQuestColors.popGreen,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
            shadowOffset: const Offset(2, 2),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  hasDetected ? Icons.check_circle_rounded : Icons.qr_code_scanner_rounded,
                  size: 16,
                  color: WakeQuestColors.ink,
                ),
                const SizedBox(width: 6),
                const Text(
                  '1. Pindai QR',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 12.5,
                    color: WakeQuestColors.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: BrutalBox(
            color: hasDetected ? WakeQuestColors.popYellow : WakeQuestColors.card,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
            shadowOffset: const Offset(2, 2),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.label_important_rounded, size: 16, color: WakeQuestColors.ink),
                SizedBox(width: 6),
                Text(
                  '2. Konfirmasi',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 12.5,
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

  Widget _buildPermissionBlockedCard() {
    return BrutalFolderCard(
      tabColor: WakeQuestColors.popPink,
      tabLabel: 'IZIN KAMERA',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Akses Kamera Diperlukan',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: WakeQuestColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'WakeQuest memerlukan kamera untuk memindai QR Code secara lokal. Tidak ada gambar yang disimpan atau dikirim ke server.',
            style: TextStyle(fontSize: 13, color: WakeQuestColors.inkMuted, height: 1.4),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const ValueKey('qr-scan-grant-camera-btn'),
              onPressed: () => setState(() => _cameraGranted = true),
              icon: const Icon(Icons.videocam_rounded),
              label: const Text('Izinkan Kamera'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildViewfinderStage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BrutalBox(
          color: WakeQuestColors.ink,
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Container(
                height: 220,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: const Color(0xFF1F242D),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: WakeQuestColors.popGreen, width: 2.5),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.qr_code_scanner_rounded,
                      size: 64,
                      color: _torchOn
                          ? WakeQuestColors.popYellow
                          : WakeQuestColors.popGreen,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Arahkan Kamera ke QR Code Target',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _torchOn
                          ? 'Senter aktif · Deteksi lokal siap'
                          : 'Deteksi offline · Posisikan QR di tengah kotak',
                      style: const TextStyle(
                        color: Color(0xFFD1D5DB),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const ValueKey('simulate-qr-capture-btn'),
                  onPressed: () => _onQrCaptured(
                    'WAKEQUEST-QR-SCANNED-901',
                    suggestedLabel: 'QR Kamar Mandi',
                  ),
                  icon: const Icon(Icons.center_focus_strong_rounded),
                  label: const Text('Simulasikan Pindai QR'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        BrutalFolderCard(
          tabColor: WakeQuestColors.popSky,
          tabLabel: 'CONTOH QR CEPAT',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final sample in QrTargetDraft.sampleTemplates)
                ActionChip(
                  key: ValueKey('scan-sample-${sample.id}'),
                  avatar: const Icon(Icons.qr_code_rounded, size: 16),
                  label: Text(sample.label),
                  onPressed: () => _onQrCaptured(
                    sample.qrValue,
                    suggestedLabel: sample.label,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildConfirmStage() {
    return BrutalFolderCard(
      tabColor: WakeQuestColors.popGreen,
      tabLabel: 'QR TERDETEKSI',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const BrutalIconSquare(
                icon: Icons.check_circle_rounded,
                color: WakeQuestColors.popGreen,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'QR Berhasil Dipindai!',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: WakeQuestColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _detectedPayload!,
                      key: const ValueKey('detected-qr-payload-text'),
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: WakeQuestColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            key: const ValueKey('confirm-qr-label-input'),
            controller: _labelController,
            decoration: const InputDecoration(
              labelText: 'Nama Target QR',
              prefixIcon: Icon(Icons.place_rounded),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const ValueKey('confirm-qr-hint-input'),
            controller: _hintController,
            decoration: const InputDecoration(
              labelText: 'Catatan Lokasi (opsional)',
              prefixIcon: Icon(Icons.notes_rounded),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey('rescan-qr-btn'),
                  onPressed: _resetScan,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Pindai Ulang'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  key: const ValueKey('save-registered-qr-btn'),
                  onPressed: _confirmAndSave,
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: const Text('Simpan Target'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
