import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/app/widgets/brutal_widgets.dart';

/// Theme selector with live interactive miniature alarm card preview.
/// Supports `LIGHT`, `DARK`, and `SYSTEM` matching `AppSettings.themeMode`.
class ThemePickerCard extends StatelessWidget {
  const ThemePickerCard({
    super.key,
    required this.selectedMode,
    required this.onModeChanged,
  });

  /// One of `'LIGHT'`, `'DARK'`, or `'SYSTEM'`.
  final String selectedMode;
  final ValueChanged<String> onModeChanged;

  static const Color darkCanvas = Color(0xFF141418);
  static const Color darkCard = Color(0xFF1F1F26);
  static const Color darkBorder = Color(0xFFF4F1EA);

  @override
  Widget build(BuildContext context) {
    final normalized = selectedMode.toUpperCase();
    final systemIsDark =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final previewDark =
        normalized == 'DARK' || (normalized == 'SYSTEM' && systemIsDark);

    final previewBg = previewDark ? darkCanvas : WakeQuestColors.canvas;
    final previewCard = previewDark ? darkCard : WakeQuestColors.card;
    final previewBorder = previewDark ? darkBorder : WakeQuestColors.ink;
    final previewText = previewDark ? Colors.white : WakeQuestColors.ink;
    final previewMuted =
        previewDark ? const Color(0xFFB4B4C2) : WakeQuestColors.inkMuted;

    return BrutalFolderCard(
      key: const ValueKey('theme-picker-card'),
      tabColor: WakeQuestColors.popPurple,
      tabLabel: 'TEMA & TAMPILAN',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mode Tema Aplikasi',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: WakeQuestColors.ink,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Pilih tampilan yang nyaman dilihat saat bangun pagi.',
                      style: TextStyle(
                        fontSize: 12,
                        color: WakeQuestColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              BrutalTag(
                key: const ValueKey('theme-preview-active-label'),
                label: _labelFor(normalized),
                color: previewDark
                    ? WakeQuestColors.popPurple
                    : WakeQuestColors.popYellow,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _ThemeModeOptionTile(
                  key: const ValueKey('theme-option-LIGHT'),
                  icon: Icons.wb_sunny_rounded,
                  title: 'Terang',
                  subtitle: 'Neo-Pop',
                  accent: WakeQuestColors.popYellow,
                  selected: normalized == 'LIGHT',
                  onTap: () => onModeChanged('LIGHT'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ThemeModeOptionTile(
                  key: const ValueKey('theme-option-DARK'),
                  icon: Icons.dark_mode_rounded,
                  title: 'Gelap',
                  subtitle: 'Malam',
                  accent: WakeQuestColors.popPurple,
                  selected: normalized == 'DARK',
                  onTap: () => onModeChanged('DARK'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ThemeModeOptionTile(
                  key: const ValueKey('theme-option-SYSTEM'),
                  icon: Icons.brightness_auto_rounded,
                  title: 'Sistem',
                  subtitle: 'Otomatis',
                  accent: WakeQuestColors.popSky,
                  selected: normalized == 'SYSTEM',
                  onTap: () => onModeChanged('SYSTEM'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          AnimatedContainer(
            key: const ValueKey('theme-live-preview-surface'),
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: previewBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: WakeQuestColors.ink, width: 2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'PRATINJAU LANGSUNG',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.4,
                        color: previewMuted,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: previewDark
                            ? WakeQuestColors.popLime
                            : WakeQuestColors.popYellow,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: WakeQuestColors.ink,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        previewDark ? 'MODE GELAP' : 'MODE TERANG',
                        key: const ValueKey('theme-live-preview-mode-chip'),
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: WakeQuestColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: previewCard,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: previewBorder, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: previewDark
                            ? WakeQuestColors.popPurple
                            : WakeQuestColors.ink,
                        offset: const Offset(3, 3),
                        blurRadius: 0,
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: WakeQuestColors.popYellow,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: WakeQuestColors.ink,
                            width: 1.8,
                          ),
                        ),
                        child: const Icon(
                          Icons.alarm_rounded,
                          size: 20,
                          color: WakeQuestColors.ink,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '06:00',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                color: previewText,
                                height: 1.05,
                              ),
                            ),
                            Text(
                              'Bangun Pagi · Math + QR',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: previewMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: WakeQuestColors.popGreen,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: WakeQuestColors.ink,
                            width: 1.6,
                          ),
                        ),
                        child: const Text(
                          'AKTIF',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            color: WakeQuestColors.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _labelFor(String mode) {
    switch (mode) {
      case 'DARK':
        return 'Gelap';
      case 'SYSTEM':
        return 'Ikuti Sistem';
      case 'LIGHT':
      default:
        return 'Terang';
    }
  }
}

class _ThemeModeOptionTile extends StatelessWidget {
  const _ThemeModeOptionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return BrutalBox(
      color: selected ? accent : WakeQuestColors.canvas,
      radius: 12,
      shadowOffset: selected ? const Offset(3, 3) : const Offset(1.5, 1.5),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 20, color: WakeQuestColors.ink),
          const SizedBox(height: 5),
          Text(
            title,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
              color: WakeQuestColors.ink,
            ),
          ),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: selected ? WakeQuestColors.ink : WakeQuestColors.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}
