import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';

/// Optional media permissions card for Camera (QR & Photo Challenges) and
/// Local Audio Storage (Custom Alarm Ringtones), styled in Neo-Brutalist Pop.
class CameraAudioPermissionCard extends StatelessWidget {
  const CameraAudioPermissionCard({
    super.key,
    required this.cameraGranted,
    required this.audioStorageGranted,
    required this.onRequestCamera,
    required this.onRequestAudioStorage,
  });

  final bool cameraGranted;
  final bool audioStorageGranted;
  final VoidCallback onRequestCamera;
  final VoidCallback onRequestAudioStorage;

  @override
  Widget build(BuildContext context) {
    final bothGranted = cameraGranted && audioStorageGranted;
    return BrutalFolderCard(
      key: const ValueKey('camera-audio-permission-card'),
      tabColor: bothGranted ? WakeQuestColors.popGreen : WakeQuestColors.popSky,
      tabLabel: 'IZIN KAMERA & AUDIO LOKAL',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Izin opsional ini hanya diminta saat kamu memakai Tantangan QR/Foto atau nada dering kustom dari penyimpanan HP.',
            style: TextStyle(
              fontSize: 12,
              color: WakeQuestColors.inkMuted,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          _MediaPermissionTile(
            tileKey: const ValueKey('media-perm-camera-tile'),
            buttonKey: const ValueKey('media-perm-camera-btn'),
            icon: Icons.photo_camera_rounded,
            title: 'Akses Kamera (QR & Foto)',
            granted: cameraGranted,
            activeSummary:
                'Aktif · Pemindaian QR & pengenalan objek 100% lokal di perangkat.',
            deniedSummary:
                'Belum aktif · Tanpa izin ini, tantangan QR/Foto otomatis beralih ke fallback Math/Typing.',
            onAction: onRequestCamera,
          ),
          const SizedBox(height: 10),
          _MediaPermissionTile(
            tileKey: const ValueKey('media-perm-audio-tile'),
            buttonKey: const ValueKey('media-perm-audio-btn'),
            icon: Icons.library_music_rounded,
            title: 'Akses Audio Penyimpanan HP',
            granted: audioStorageGranted,
            activeSummary:
                'Aktif · Kamu bisa memilih file MP3/OGG lokal sebagai suara alarm.',
            deniedSummary:
                'Belum aktif · Nada dering bawaan WakeQuest tetap dapat digunakan tanpa izin ini.',
            onAction: onRequestAudioStorage,
          ),
        ],
      ),
    );
  }
}

class _MediaPermissionTile extends StatelessWidget {
  const _MediaPermissionTile({
    required this.tileKey,
    required this.buttonKey,
    required this.icon,
    required this.title,
    required this.granted,
    required this.activeSummary,
    required this.deniedSummary,
    required this.onAction,
  });

  final Key tileKey;
  final Key buttonKey;
  final IconData icon;
  final String title;
  final bool granted;
  final String activeSummary;
  final String deniedSummary;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: tileKey,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: granted
            ? WakeQuestColors.popGreen.withValues(alpha: 0.14)
            : WakeQuestColors.canvas,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: WakeQuestColors.ink, width: 1.8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BrutalIconSquare(
            icon: icon,
            color: granted ? WakeQuestColors.popGreen : WakeQuestColors.popSky,
            size: 38,
            iconSize: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        color: WakeQuestColors.ink,
                      ),
                    ),
                    BrutalTag(
                      label: granted ? 'AKTIF' : 'OPSIONAL',
                      color: granted
                          ? WakeQuestColors.popGreen
                          : WakeQuestColors.surfaceTint,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  granted ? activeSummary : deniedSummary,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: WakeQuestColors.inkMuted,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            key: buttonKey,
            onPressed: onAction,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            ),
            child: Text(granted ? 'Aktif' : 'Izinkan'),
          ),
        ],
      ),
    );
  }
}
