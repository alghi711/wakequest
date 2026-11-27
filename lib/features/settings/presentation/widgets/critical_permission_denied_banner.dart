import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';

/// High-contrast Neo-Brutalist warning banner shown whenever one or more
/// critical Android alarm permissions are denied, with exact impact bullets
/// and one-tap remediation CTA.
class CriticalPermissionDeniedBanner extends StatelessWidget {
  const CriticalPermissionDeniedBanner({
    super.key,
    required this.repository,
    this.onFixPermission,
    this.onOpenGuide,
  });

  final PermissionRepository repository;
  final ValueChanged<AppPermissionType>? onFixPermission;
  final VoidCallback? onOpenGuide;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: repository,
      builder: (context, _) {
        final missing = repository.missingCriticalPermissions;
        if (missing.isEmpty) {
          return const SizedBox.shrink();
        }

        final firstMissing = missing.first;
        return BrutalBox(
          key: const ValueKey('critical-permission-denied-banner'),
          color: WakeQuestColors.popPink.withValues(alpha: 0.24),
          padding: const EdgeInsets.all(14),
          shadowOffset: const Offset(4, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const BrutalIconSquare(
                    icon: Icons.gpp_maybe_rounded,
                    color: WakeQuestColors.popPink,
                    size: 40,
                    iconSize: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${missing.length} Izin Penting Ditolak',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: WakeQuestColors.ink,
                          ),
                        ),
                        const Text(
                          'Alarm tetap dicadangkan dengan mode fallback, namun tidak seakurat mode penuh.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: WakeQuestColors.ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              for (final type in missing) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '• ',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: WakeQuestColors.ink,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          '${type.shortLabel}: ${type.impactWhenDenied}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: WakeQuestColors.ink,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      key: const ValueKey('critical-banner-fix-btn'),
                      onPressed: () {
                        if (onFixPermission != null) {
                          onFixPermission!(firstMissing);
                        } else {
                          repository.setPermission(firstMissing, true);
                        }
                      },
                      icon: const Icon(Icons.build_circle_rounded, size: 17),
                      label: Text('Aktifkan ${firstMissing.shortLabel}'),
                    ),
                  ),
                  if (onOpenGuide != null) ...[
                    const SizedBox(width: 8),
                    OutlinedButton(
                      key: const ValueKey('critical-banner-guide-btn'),
                      onPressed: onOpenGuide,
                      child: const Text('Panduan'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
