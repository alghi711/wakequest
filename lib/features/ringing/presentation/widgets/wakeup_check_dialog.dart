import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';

enum WakeUpCheckOutcome {
  confirmedAwake,
  timedOutReRing,
}

/// Neo-Brutalist Pop Wake-up Check dialog shown several minutes after an alarm
/// is dismissed to verify the user has not fallen back asleep.
class WakeUpCheckDialog extends StatefulWidget {
  const WakeUpCheckDialog({
    super.key,
    required this.alarmLabel,
    required this.delayMinutes,
    this.responseWindowSeconds = 30,
    this.autoTick = true,
  });

  final String alarmLabel;
  final int delayMinutes;
  final int responseWindowSeconds;
  final bool autoTick;

  static Future<WakeUpCheckOutcome?> show(
    BuildContext context, {
    required String alarmLabel,
    required int delayMinutes,
    int responseWindowSeconds = 30,
    bool autoTick = true,
  }) {
    return showDialog<WakeUpCheckOutcome>(
      context: context,
      barrierDismissible: false,
      builder: (_) => WakeUpCheckDialog(
        alarmLabel: alarmLabel,
        delayMinutes: delayMinutes,
        responseWindowSeconds: responseWindowSeconds,
        autoTick: autoTick,
      ),
    );
  }

  @override
  State<WakeUpCheckDialog> createState() => _WakeUpCheckDialogState();
}

class _WakeUpCheckDialogState extends State<WakeUpCheckDialog> {
  late int _remainingSeconds;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _remainingSeconds = widget.responseWindowSeconds;
    if (widget.autoTick) {
      _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        if (_remainingSeconds <= 1) {
          _countdownTimer?.cancel();
          Navigator.of(context).pop(WakeUpCheckOutcome.timedOutReRing);
        } else {
          setState(() => _remainingSeconds--);
        }
      });
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  String get _formattedCountdown {
    final mm = (_remainingSeconds ~/ 60).toString().padLeft(2, '0');
    final ss = (_remainingSeconds % 60).toString().padLeft(2, '0');
    return '$mm:$ss';
  }

  double get _progress {
    if (widget.responseWindowSeconds <= 0) return 0;
    return (_remainingSeconds / widget.responseWindowSeconds).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final isUrgent = _remainingSeconds <= 10;

    return AlertDialog(
      key: const Key('wakeup-check-dialog'),
      title: const Row(
        children: [
          BrutalIconSquare(
            icon: Icons.wb_sunny_rounded,
            color: WakeQuestColors.popLime,
            size: 40,
            iconSize: 22,
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text('Sudah Benar-Benar Bangun?'),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Wake-up Check untuk "${widget.alarmLabel}" (+${widget.delayMinutes} menit setelah alarm dimatikan).',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: WakeQuestColors.ink,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isUrgent
                    ? WakeQuestColors.popPink.withValues(alpha: 0.22)
                    : WakeQuestColors.popYellow.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: WakeQuestColors.ink, width: 1.8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Batas konfirmasi',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: WakeQuestColors.ink,
                        ),
                      ),
                      Text(
                        _formattedCountdown,
                        key: const Key('wakeup-check-countdown'),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: WakeQuestColors.ink,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 12,
                    decoration: BoxDecoration(
                      color: WakeQuestColors.card,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: WakeQuestColors.ink, width: 1.6),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: _progress,
                        child: Container(
                          color: isUrgent
                              ? WakeQuestColors.popPink
                              : WakeQuestColors.popGreen,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Jika tidak dikonfirmasi sebelum waktu habis, alarm akan berbunyi kembali otomatis.',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: WakeQuestColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        OutlinedButton(
          key: const Key('wakeup-check-timeout-sim-button'),
          onPressed: () =>
              Navigator.of(context).pop(WakeUpCheckOutcome.timedOutReRing),
          child: const Text('Simulasi Habis Waktu'),
        ),
        FilledButton.icon(
          key: const Key('wakeup-check-confirm-button'),
          style: FilledButton.styleFrom(
            backgroundColor: WakeQuestColors.popGreen,
            foregroundColor: WakeQuestColors.ink,
          ),
          onPressed: () =>
              Navigator.of(context).pop(WakeUpCheckOutcome.confirmedAwake),
          icon: const Icon(Icons.check_circle_rounded, size: 18),
          label: const Text('Ya, Saya Sudah Bangun'),
        ),
      ],
    );
  }
}
