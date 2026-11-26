import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';

class BrutalBox extends StatelessWidget {
  const BrutalBox({
    super.key,
    required this.child,
    this.color = WakeQuestColors.card,
    this.padding,
    this.radius = 16,
    this.shadowOffset = const Offset(4, 4),
    this.borderWidth = 2,
    this.onTap,
  });

  final Widget child;
  final Color color;
  final EdgeInsetsGeometry? padding;
  final double radius;
  final Offset shadowOffset;
  final double borderWidth;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: WakeQuestColors.ink, width: borderWidth),
        boxShadow: [
          BoxShadow(
            color: WakeQuestColors.ink,
            offset: shadowOffset,
            blurRadius: 0,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular((radius - borderWidth).clamp(0, radius)),
        child: Material(
          color: Colors.transparent,
          child: onTap != null
              ? InkWell(
                  onTap: onTap,
                  child: Padding(
                    padding: padding ?? EdgeInsets.zero,
                    child: child,
                  ),
                )
              : Padding(
                  padding: padding ?? EdgeInsets.zero,
                  child: child,
                ),
        ),
      ),
    );

    return box;
  }
}

/// Folder-tab neo-brutalist card inspired by the visual reference.
class BrutalFolderCard extends StatelessWidget {
  const BrutalFolderCard({
    super.key,
    required this.tabColor,
    required this.child,
    this.tabLabel,
    this.tabWidth = 104,
    this.bodyColor = WakeQuestColors.card,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  final Color tabColor;
  final String? tabLabel;
  final double tabWidth;
  final Color bodyColor;
  final EdgeInsetsGeometry padding;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 10),
          child: Container(
            constraints: BoxConstraints(minWidth: tabWidth),
            padding: EdgeInsets.symmetric(
              horizontal: tabLabel != null ? 10 : 0,
              vertical: tabLabel != null ? 3 : 5,
            ),
            decoration: BoxDecoration(
              color: tabColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(9),
              ),
              border: const Border(
                top: BorderSide(color: WakeQuestColors.ink, width: 2),
                left: BorderSide(color: WakeQuestColors.ink, width: 2),
                right: BorderSide(color: WakeQuestColors.ink, width: 2),
              ),
            ),
            child: tabLabel != null
                ? Text(
                    tabLabel!,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: WakeQuestColors.ink,
                      letterSpacing: 0.2,
                    ),
                  )
                : const SizedBox(height: 2),
          ),
        ),
        BrutalBox(
          color: bodyColor,
          radius: 16,
          shadowOffset: const Offset(4, 4),
          padding: padding,
          onTap: onTap,
          child: child,
        ),
      ],
    );
  }
}

class BrutalIconSquare extends StatelessWidget {
  const BrutalIconSquare({
    super.key,
    required this.icon,
    required this.color,
    this.size = 44,
    this.iconSize = 22,
    this.iconColor = WakeQuestColors.ink,
  });

  final IconData icon;
  final Color color;
  final double size;
  final double iconSize;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: WakeQuestColors.ink, width: 2),
      ),
      child: Icon(icon, size: iconSize, color: iconColor),
    );
  }
}

class BrutalSquareActionButton extends StatelessWidget {
  const BrutalSquareActionButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.color = WakeQuestColors.card,
    this.size = 44,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final button = BrutalBox(
      color: color,
      radius: 12,
      shadowOffset: const Offset(3, 3),
      onTap: onTap,
      child: SizedBox(
        width: size,
        height: size,
        child: Icon(icon, size: 22, color: WakeQuestColors.ink),
      ),
    );

    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: button);
    }
    return button;
  }
}

class BrutalTag extends StatelessWidget {
  const BrutalTag({
    super.key,
    required this.label,
    this.icon,
    this.color = WakeQuestColors.surfaceTint,
    this.textColor = WakeQuestColors.ink,
  });

  final String label;
  final IconData? icon;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: WakeQuestColors.ink, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12.5, color: textColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}
