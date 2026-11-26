import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/features/qr_photo/models/qr_photo_config.dart';

/// Embeddable Neo-Brutalist QR Scan Challenge panel executed while an alarm is ringing.
/// Validates scanned payloads against [expectedTarget] with torch toggle, wrong-QR
/// feedback, and a camera-failure fallback trigger.
class QrChallengePanel extends StatefulWidget {
  const QrChallengePanel({
    super.key,
    required this.expectedTarget,
    required this.onCompleted,
    required this.onWrongAttempt,
    this.cameraPermissionGranted = true,
    this.onRequestFallback,
  });

  final QrTargetDraft expectedTarget;
  final VoidCallback onCompleted;
  final ValueChanged<String> onWrongAttempt;
  final bool cameraPermissionGranted;
  final VoidCallback? onRequestFallback;

  @override
  State<QrChallengePanel> createState() => _QrChallengePanelState();
}

class _QrChallengePanelState extends State<QrChallengePanel> {
  bool _torchOn = false;
  bool _matched = false;
  String? _lastWrongPayload;
  int _wrongAttempts = 0;

  void _handleScannedPayload(String scannedValue) {
    if (_matched) return;
    final normScanned = scannedValue.trim();
    final normExpected = widget.expectedTarget.qrValue.trim();

    if (normScanned == normExpected && normExpected.isNotEmpty) {
      setState(() {
        _matched = true;
        _lastWrongPayload = null;
      });
      widget.onCompleted();
    } else {
      setState(() {
        _wrongAttempts++;
        _lastWrongPayload = normScanned;
      });
      widget.onWrongAttempt(
        'QR tidak cocok (${normScanned.isEmpty ? "kosong" : normScanned}). Pindai ${widget.expectedTarget.displayLabel}.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BrutalFolderCard(
          tabColor: _matched ? WakeQuestColors.popGreen : WakeQuestColors.popYellow,
          tabLabel: _matched ? 'QR COCOK!' : 'TARGET QR',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  BrutalIconSquare(
                    icon: _matched
                        ? Icons.verified_rounded
                        : Icons.qr_code_scanner_rounded,
                    color: _matched
                        ? WakeQuestColors.popGreen
                        : WakeQuestColors.popYellow,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.expectedTarget.displayLabel,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: WakeQuestColors.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.expectedTarget.locationHint.isNotEmpty
                              ? widget.expectedTarget.locationHint
                              : 'Pergi ke lokasi QR dan arahkan kamera untuk mematikan alarm.',
                          style: const TextStyle(
                            fontSize: 12,
                            color: WakeQuestColors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.cameraPermissionGranted && !_matched)
                    BrutalSquareActionButton(
                      key: const ValueKey('qr-ring-torch-btn'),
                      icon: _torchOn
                          ? Icons.flash_on_rounded
                          : Icons.flash_off_rounded,
                      color: _torchOn
                          ? WakeQuestColors.popYellow
                          : WakeQuestColors.card,
                      size: 38,
                      tooltip: 'Senter',
                      onTap: () => setState(() => _torchOn = !_torchOn),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              if (!widget.cameraPermissionGranted)
                BrutalBox(
                  color: WakeQuestColors.popPeach,
                  padding: const EdgeInsets.all(14),
                  shadowOffset: const Offset(2, 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Kamera Tidak Tersedia / Izin Ditolak',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 13.5,
                          color: WakeQuestColors.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Beralih ke tantangan pengganti (Math/Typing) atau gunakan Hentikan Darurat.',
                        style: TextStyle(
                          fontSize: 12,
                          color: WakeQuestColors.inkMuted,
                        ),
                      ),
                      if (widget.onRequestFallback != null) ...[
                        const SizedBox(height: 10),
                        FilledButton.icon(
                          key: const ValueKey('qr-camera-fallback-btn'),
                          onPressed: widget.onRequestFallback,
                          icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                          label: const Text('Gunakan Tantangan Pengganti'),
                        ),
                      ],
                    ],
                  ),
                )
              else
                Container(
                  height: 196,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: WakeQuestColors.ink,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _matched
                          ? WakeQuestColors.popGreen
                          : _lastWrongPayload != null
                              ? WakeQuestColors.popPink
                              : WakeQuestColors.popYellow,
                      width: 2.5,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _matched
                            ? Icons.check_circle_rounded
                            : Icons.qr_code_2_rounded,
                        size: 56,
                        color: _matched
                            ? WakeQuestColors.popGreen
                            : _lastWrongPayload != null
                                ? WakeQuestColors.popPink
                                : WakeQuestColors.popYellow,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _matched
                            ? 'QR Cocok! Alarm siap dimatikan.'
                            : 'Arahkan ke ${widget.expectedTarget.displayLabel}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _torchOn
                            ? 'Senter menyala · 100% lokal'
                            : 'Target: ${widget.expectedTarget.maskedPreview}',
                        style: const TextStyle(
                          color: Color(0xFFD1D5DB),
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              if (_lastWrongPayload != null) ...[
                const SizedBox(height: 10),
                BrutalBox(
                  color: WakeQuestColors.popPink,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  shadowOffset: const Offset(2, 2),
                  child: Text(
                    'QR salah terdeteksi ($_wrongAttempts×). Pastikan kamu memindai ${widget.expectedTarget.displayLabel}.',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: WakeQuestColors.ink,
                    ),
                  ),
                ),
              ],
              if (widget.cameraPermissionGranted && !_matched) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        key: const ValueKey('qr-simulate-wrong-btn'),
                        onPressed: () =>
                            _handleScannedPayload('WRONG-QR-CODE-999'),
                        child: const Text('Uji QR Salah'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        key: const ValueKey('qr-simulate-match-btn'),
                        onPressed: () =>
                            _handleScannedPayload(widget.expectedTarget.qrValue),
                        icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                        label: const Text('Pindai Cocok'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (widget.onRequestFallback != null && widget.cameraPermissionGranted) ...[
          const SizedBox(height: 10),
          TextButton.icon(
            key: const ValueKey('qr-switch-fallback-link'),
            onPressed: widget.onRequestFallback,
            icon: const Icon(Icons.help_outline_rounded, size: 17),
            label: const Text('QR rusak atau gelap? Pindah ke tantangan pengganti'),
          ),
        ],
      ],
    );
  }
}

/// Full-screen standalone wrapper for QR Challenge when alarm rings, with
/// unconditional Emergency Stop bar always reachable at the bottom.
class QrChallengeRingPage extends StatelessWidget {
  const QrChallengeRingPage({
    super.key,
    required this.alarmLabel,
    required this.expectedTarget,
    this.cameraPermissionGranted = true,
    this.onCompleted,
    this.onEmergencyStop,
    this.onSwitchToFallback,
  });

  final String alarmLabel;
  final QrTargetDraft expectedTarget;
  final bool cameraPermissionGranted;
  final VoidCallback? onCompleted;
  final VoidCallback? onEmergencyStop;
  final VoidCallback? onSwitchToFallback;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WakeQuestColors.canvas,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text('Pindai QR · $alarmLabel'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Center(
              child: BrutalTag(
                label: 'ALARM AKTIF',
                color: WakeQuestColors.popPink,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          children: [
            QrChallengePanel(
              expectedTarget: expectedTarget,
              cameraPermissionGranted: cameraPermissionGranted,
              onCompleted: () => onCompleted?.call(),
              onWrongAttempt: (_) {},
              onRequestFallback: onSwitchToFallback,
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
          child: BrutalBox(
            key: const ValueKey('qr-ring-emergency-stop-btn'),
            color: WakeQuestColors.popPink,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            shadowOffset: const Offset(3, 3),
            onTap: onEmergencyStop,
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.emergency_rounded, color: WakeQuestColors.ink, size: 20),
                SizedBox(width: 8),
                Text(
                  'Hentikan Darurat (Tanpa Pindai QR)',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13.5,
                    color: WakeQuestColors.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
