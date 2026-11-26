import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';

/// Fallback advisory card displayed when Android 14+ `USE_FULL_SCREEN_INTENT`
/// permission is unavailable, explaining high-priority notification behavior
/// and offering a direct path to enable full-screen alarm display.
class FullScreenPermissionFallbackCard extends StatelessWidget {
  const FullScreenPermissionFallbackCard({
    super.key,
    required this.alarmLabel,
    required this.formattedTime,
    required this.onOpenSettings,
    this.onDismiss,
  });

  final String alarmLabel;
  final String formattedTime;
  final VoidCallback onOpenSettings;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    return BrutalFolderCard(
      key: const Key('fullscreen-fallback-card'),
      tabColor: WakeQuestColors.popPink,
      tabLabel: 'FALLBACK NOTIFIKASI',
      bodyColor: WakeQuestColors.card,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const BrutalIconSquare(
                icon: Icons.fullscreen_exit_rounded,
                color: WakeQuestColors.popPeach,
                size: 36,
                iconSize: 19,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Izin Layar Penuh Belum Aktif',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        color: WakeQuestColors.ink,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Saat layar terkunci, alarm tetap berbunyi lewat notifikasi prioritas tinggi. Aktifkan izin Full-Screen Intent agar layar alarm langsung muncul penuh.',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: WakeQuestColors.inkMuted,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              if (onDismiss != null)
                IconButton(
                  key: const Key('fullscreen-fallback-dismiss-button'),
                  tooltip: 'Tutup info fallback',
                  onPressed: onDismiss,
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: WakeQuestColors.ink,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 10),
          // Mock heads-up notification fallback preview
          Container(
            key: const Key('fullscreen-fallback-notification-preview'),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: WakeQuestColors.surfaceTint,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: WakeQuestColors.ink, width: 1.6),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.notifications_active_rounded,
                  size: 18,
                  color: WakeQuestColors.ink,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Notifikasi Prioritas · $formattedTime · $alarmLabel',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: WakeQuestColors.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                const BrutalTag(
                  label: 'Darurat Aktif',
                  color: WakeQuestColors.popPink,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 40,
            child: FilledButton.icon(
              key: const Key('fullscreen-fallback-grant-button'),
              onPressed: onOpenSettings,
              style: FilledButton.styleFrom(
                backgroundColor: WakeQuestColors.popYellow,
                foregroundColor: WakeQuestColors.ink,
              ),
              icon: const Icon(Icons.settings_rounded, size: 17),
              label: const Text(
                'Aktifkan Izin Layar Penuh',
                style: TextStyle(fontSize: 12.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
