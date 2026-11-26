import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';

/// Always-accessible Emergency Stop control that allows stopping an active
/// alarm immediately without solving any challenges and without interfering
/// with Android system emergency features.
class EmergencyStopControl extends StatelessWidget {
  const EmergencyStopControl({
    super.key,
    required this.alarmLabel,
    required this.onConfirmedEmergencyStop,
    this.requireConfirmation = true,
  });

  final String alarmLabel;
  final VoidCallback onConfirmedEmergencyStop;
  final bool requireConfirmation;

  Future<void> _handlePressed(BuildContext context) async {
    if (!requireConfirmation) {
      onConfirmedEmergencyStop();
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (context) => AlertDialog(
        key: const Key('emergency-stop-confirm-dialog'),
        title: const Row(
          children: [
            BrutalIconSquare(
              icon: Icons.emergency_rounded,
              color: WakeQuestColors.popPink,
              size: 38,
              iconSize: 20,
            ),
            SizedBox(width: 10),
            Expanded(child: Text('Hentikan Alarm Darurat?')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Alarm "$alarmLabel" akan langsung dihentikan sekarang tanpa menyelesaikan tantangan.',
              style: const TextStyle(
                color: WakeQuestColors.ink,
                fontWeight: FontWeight.w700,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: WakeQuestColors.surfaceTint,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: WakeQuestColors.ink, width: 1.6),
              ),
              child: const Text(
                '• Suara & getaran berhenti seketika.\n'
                '• Tercatat sebagai Penghentian Darurat di riwayat.\n'
                '• Tidak menghalangi tombol atau panggilan darurat ponsel.',
                style: TextStyle(
                  fontSize: 12,
                  color: WakeQuestColors.inkMuted,
                  fontWeight: FontWeight.w600,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
        actions: [
          OutlinedButton(
            key: const Key('emergency-stop-cancel-button'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton.icon(
            key: const Key('emergency-stop-confirm-button'),
            style: FilledButton.styleFrom(
              backgroundColor: WakeQuestColors.popPink,
              foregroundColor: WakeQuestColors.ink,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            icon: const Icon(Icons.stop_circle_rounded, size: 18),
            label: const Text('Ya, Hentikan Sekarang'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      onConfirmedEmergencyStop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label:
          'Hentikan darurat tanpa tantangan untuk alarm $alarmLabel. Selalu dapat diakses.',
      child: BrutalBox(
        key: const Key('ring-emergency-stop-card'),
        color: WakeQuestColors.card,
        radius: 15,
        shadowOffset: const Offset(3, 3),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 48,
              child: FilledButton.icon(
                key: const Key('ring-emergency-stop-button'),
                onPressed: () => _handlePressed(context),
                style: FilledButton.styleFrom(
                  backgroundColor: WakeQuestColors.popPink,
                  foregroundColor: WakeQuestColors.ink,
                ),
                icon: const Icon(Icons.emergency_rounded),
                label: const Text('Hentikan Darurat (Tanpa Tantangan)'),
              ),
            ),
            const SizedBox(height: 8),
            const Row(
              children: [
                Icon(
                  Icons.shield_outlined,
                  size: 14,
                  color: WakeQuestColors.inkMuted,
                ),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Akses darurat selalu tersedia tanpa tantangan & tidak memblokir fungsi darurat HP.',
                    key: Key('ring-emergency-safety-note'),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: WakeQuestColors.inkMuted,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
