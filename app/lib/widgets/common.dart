import 'package:flutter/material.dart';

import '../theme.dart';

/// Soft rounded card used everywhere on the light screens.
class StudeCard extends StatelessWidget {
  const StudeCard({
    super.key,
    required this.child,
    this.color = C.card,
    this.padding = const EdgeInsets.all(18),
    this.radius = 26,
  });

  final Widget child;
  final Color color;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: child,
      );
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action, this.onAction});

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: ts(20, w: FontWeight.w700)),
          if (action != null)
            GestureDetector(
              onTap: onAction,
              child: Text(action!, style: ts(13, c: C.mute)),
            ),
        ],
      );
}

/// Big yellow pill button (like "Create a New Journal").
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.color = C.yellow,
    this.textColor = C.ink,
    this.icon,
  });

  final String label;
  final VoidCallback? onTap;
  final Color color;
  final Color textColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: onTap == null ? color.withValues(alpha: 0.45) : color,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, color: textColor, size: 20),
                const SizedBox(width: 8),
              ],
              Text(label, style: ts(16, w: FontWeight.w700, c: textColor)),
            ],
          ),
        ),
      );
}

/// Floating pill navigation with a round yellow centre button (home reference).
class PillNav extends StatelessWidget {
  const PillNav({
    super.key,
    required this.index,
    required this.onTap,
    required this.onCenter,
    required this.labels,
    this.dark = false,
    this.centerIcon = Icons.add_rounded,
  });

  final int index;
  final ValueChanged<int> onTap;
  final VoidCallback onCenter;
  final List<String> labels;
  final bool dark;
  final IconData centerIcon;

  static const _icons = [
    Icons.home_rounded,
    Icons.route_rounded,
    Icons.bar_chart_rounded,
    Icons.grid_view_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    final bg = dark ? C.night2 : const Color(0xFFF4F3F1);
    Widget item(int i) {
      final selected = index == i;
      final color = selected
          ? (dark ? Colors.white : C.ink)
          : (dark ? Colors.white38 : C.mute);
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onTap(i),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(_icons[i], color: color, size: 26),
              const SizedBox(height: 3),
              Text(
                labels[i],
                style: ts(11,
                    w: selected ? FontWeight.w700 : FontWeight.w500, c: color),
              ),
            ],
          ),
        ),
      );
    }

    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Container(
        height: 78,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(40),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(dark ? 0.4 : 0.08),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            item(0),
            item(1),
            Expanded(
              child: Center(
                child: GestureDetector(
                  onTap: onCenter,
                  child: Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: C.yellow,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: C.yellow.withOpacity(0.5),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Icon(centerIcon, color: C.ink, size: 30),
                  ),
                ),
              ),
            ),
            item(2),
            item(3),
          ],
        ),
      ),
    );
  }
}

/// Folder outline from the dark reference: raised tab on the left, lower edge
/// on the right.
class FolderClipper extends CustomClipper<Path> {
  const FolderClipper();

  @override
  Path getClip(Size s) {
    final w = s.width;
    final h = s.height;
    const r = 22.0;
    final step = h * 0.13 < 18 ? 18.0 : h * 0.13;
    return Path()
      ..moveTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..lineTo(w * 0.52, 0)
      ..cubicTo(w * 0.64, 0, w * 0.62, step, w * 0.74, step)
      ..lineTo(w - r, step)
      ..quadraticBezierTo(w, step, w, step + r)
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(r, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// One of the four coloured stat folders on the dark dashboard.
class FolderCard extends StatelessWidget {
  const FolderCard({
    super.key,
    required this.color,
    required this.icon,
    required this.value,
    required this.label,
  });

  final Color color;
  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => ClipPath(
        clipper: const FolderClipper(),
        child: Container(
          color: color,
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(
                  color: C.night,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: Colors.white, size: 19),
              ),
              const Spacer(),
              Text(value, style: ts(24, w: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(label, style: ts(12, c: C.ink.withOpacity(0.65))),
            ],
          ),
        ),
      );
}
