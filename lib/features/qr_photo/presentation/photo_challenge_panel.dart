import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/features/qr_photo/models/qr_photo_config.dart';

class PhotoDetectionAttempt {
  const PhotoDetectionAttempt({
    required this.detectedLabel,
    required this.detectedDisplayName,
    required this.confidence,
    required this.matched,
    required this.feedbackMessage,
  });

  final String detectedLabel;
  final String detectedDisplayName;
  final double confidence;
  final bool matched;
  final String feedbackMessage;

  int get confidencePercent => (confidence * 100).round().clamp(0, 100);
}

/// Interactive Neo-Brutalist Photo Challenge panel executed when alarm rings.
/// Shows target object, confidence threshold meter, local ML detection feedback,
/// lighting tips, and camera-unavailable fallback.
class PhotoChallengePanel extends StatefulWidget {
  const PhotoChallengePanel({
    super.key,
    required this.target,
    required this.onCompleted,
    required this.onWrongAttempt,
    this.cameraPermissionGranted = true,
    this.onRequestFallback,
  });

  final PhotoTargetDraft target;
  final VoidCallback onCompleted;
  final ValueChanged<String> onWrongAttempt;
  final bool cameraPermissionGranted;
  final VoidCallback? onRequestFallback;

  @override
  State<PhotoChallengePanel> createState() => _PhotoChallengePanelState();
}

class _PhotoChallengePanelState extends State<PhotoChallengePanel> {
  bool _torchOn = false;
  bool _passed = false;
  int _attempts = 0;
  PhotoDetectionAttempt? _lastAttempt;

  void _evaluateCapture({
    required String detectedLabel,
    required String detectedDisplayName,
    required double confidence,
  }) {
    if (_passed) return;
    final normTarget = widget.target.targetLabel.trim().toLowerCase();
    final normDetected = detectedLabel.trim().toLowerCase();
    final meetsThreshold = confidence >= widget.target.confidenceThreshold;
    final matched = normDetected == normTarget && meetsThreshold;

    final String msg;
    if (matched) {
      msg =
          'Objek cocok! ${widget.target.displayName} dikenali ${(confidence * 100).round()}% secara lokal.';
    } else if (normDetected == normTarget && !meetsThreshold) {
      msg =
          'Objek terlihat mirip ${widget.target.displayName}, tapi akurasi baru ${(confidence * 100).round()}% (butuh ≥ ${widget.target.confidencePercent}%). Dekatkan kamera atau nyalakan lampu.';
    } else {
      msg =
          'Terdeteksi "$detectedDisplayName" (${(confidence * 100).round}%), bukan ${widget.target.displayName}. Coba arahkan ulang kamera.';
    }

    setState(() {
      _attempts++;
      _lastAttempt = PhotoDetectionAttempt(
        detectedLabel: detectedLabel,
        detectedDisplayName: detectedDisplayName,
        confidence: confidence,
        matched: matched,
        feedbackMessage: msg,
      );
      if (matched) {
        _passed = true;
      }
    });

    if (matched) {
      widget.onCompleted();
    } else {
      widget.onWrongAttempt(msg);
    }
  }

  @override
  Widget build(BuildContext context) {
    final attempt = _lastAttempt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BrutalFolderCard(
          tabColor: _passed ? WakeQuestColors.popGreen : WakeQuestColors.popPink,
          tabLabel: _passed ? 'OBJEK COCOK!' : 'FOTO OBJEK LOKAL',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  BrutalIconSquare(
                    icon: _passed
                        ? Icons.verified_rounded
                        : Icons.photo_camera_rounded,
                    color: _passed
                        ? WakeQuestColors.popGreen
                        : WakeQuestColors.popPink,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Foto: ${widget.target.displayName}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: WakeQuestColors.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Ambang lokal ≥ ${widget.target.confidencePercent}% · Tanpa upload internet',
                          style: const TextStyle(
                            fontSize: 12,
                            color: WakeQuestColors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.cameraPermissionGranted && !_passed)
                    BrutalSquareActionButton(
                      key: const ValueKey('photo-ring-torch-btn'),
                      icon: _torchOn
                          ? Icons.flash_on_rounded
                          : Icons.flash_off_rounded,
                      color: _torchOn
                          ? WakeQuestColors.popYellow
                          : WakeQuestColors.card,
                      size: 38,
                      tooltip: 'Lampu Kilat',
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
                        'Izin Kamera Tidak Aktif',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 13.5,
                          color: WakeQuestColors.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Gunakan tantangan pengganti agar alarm tetap bisa diselesaikan dengan aman.',
                        style: TextStyle(
                          fontSize: 12,
                          color: WakeQuestColors.inkMuted,
                        ),
                      ),
                      if (widget.onRequestFallback != null) ...[
                        const SizedBox(height: 10),
                        FilledButton.icon(
                          key: const ValueKey('photo-camera-fallback-btn'),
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
                      color: _passed
                          ? WakeQuestColors.popGreen
                          : (attempt != null && !attempt.matched)
                              ? WakeQuestColors.popPink
                              : WakeQuestColors.popSky,
                      width: 2.5,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _passed
                            ? Icons.check_circle_rounded
                            : Icons.center_focus_weak_rounded,
                        size: 56,
                        color: _passed
                            ? WakeQuestColors.popGreen
                            : (attempt != null && !attempt.matched)
                                ? WakeQuestColors.popPink
                                : WakeQuestColors.popYellow,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _passed
                            ? 'Terverifikasi: ${widget.target.displayName}'
                            : 'Bingkai "${widget.target.displayName}" di tengah kamera',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _torchOn
                            ? 'Lampu kilat aktif · ML Kit / TFLite lokal'
                            : 'Pastikan cahaya cukup terang untuk deteksi lokal',
                        style: const TextStyle(
                          color: Color(0xFFD1D5DB),
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              if (attempt != null) ...[
                const SizedBox(height: 12),
                BrutalBox(
                  key: const ValueKey('photo-validation-feedback-card'),
                  color: attempt.matched
                      ? WakeQuestColors.popGreen
                      : WakeQuestColors.popPeach,
                  padding: const EdgeInsets.all(12),
                  shadowOffset: const Offset(2, 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            attempt.matched
                                ? 'VALIDASI BERHASIL'
                                : 'PERCOBAAN #$_attempts BELUM COCOK',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 11.5,
                              color: WakeQuestColors.ink,
                            ),
                          ),
                          BrutalTag(
                            label:
                                '${attempt.confidencePercent}% / ${widget.target.confidencePercent}%',
                            color: WakeQuestColors.card,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                        value: attempt.confidence.clamp(0.0, 1.0),
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(99),
                        backgroundColor: WakeQuestColors.card,
                        color: attempt.matched
                            ? WakeQuestColors.ink
                            : WakeQuestColors.popPink,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        attempt.feedbackMessage,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: WakeQuestColors.ink,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (widget.cameraPermissionGranted && !_passed) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        key: const ValueKey('photo-simulate-low-confidence-btn'),
                        onPressed: () => _evaluateCapture(
                          detectedLabel: 'pillow',
                          detectedDisplayName: 'Bantal',
                          confidence: 0.42,
                        ),
                        child: const Text('Uji Gagal'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        key: const ValueKey('photo-simulate-match-btn'),
                        onPressed: () => _evaluateCapture(
                          detectedLabel: widget.target.targetLabel,
                          detectedDisplayName: widget.target.displayName,
                          confidence:
                              (widget.target.confidenceThreshold + 0.18).clamp(0.75, 0.96),
                        ),
                        icon: const Icon(Icons.camera_alt_rounded, size: 18),
                        label: const Text('Ambil Foto Cocok'),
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
            key: const ValueKey('photo-switch-fallback-link'),
            onPressed: widget.onRequestFallback,
            icon: const Icon(Icons.lightbulb_outline_rounded, size: 17),
            label: const Text('Ruangan terlalu gelap? Ganti ke tantangan alternatif'),
          ),
        ],
      ],
    );
  }
}

/// Full-screen standalone wrapper for Photo Challenge when alarm rings, with
/// always-accessible Emergency Stop control.
class PhotoChallengeRingPage extends StatelessWidget {
  const PhotoChallengeRingPage({
    super.key,
    required this.alarmLabel,
    required this.target,
    this.cameraPermissionGranted = true,
    this.onCompleted,
    this.onEmergencyStop,
    this.onSwitchToFallback,
  });

  final String alarmLabel;
  final PhotoTargetDraft target;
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
        title: Text('Tantangan Foto · $alarmLabel'),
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
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          children: [
            PhotoChallengePanel(
              target: target,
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
            key: const ValueKey('photo-ring-emergency-stop-btn'),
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
                  'Hentikan Darurat (Tanpa Foto Objek)',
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
