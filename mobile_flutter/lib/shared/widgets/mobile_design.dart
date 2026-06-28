import 'package:flutter/material.dart';

class MobileColors {
  static const Color pageBg = Color(0xFFF5F9FF);
  static const Color card = Colors.white;
  static const Color primary = Color(0xFF3F73F6);
  static const Color primaryDark = Color(0xFF102044);
  static const Color accent = Color(0xFF05B8D7);
  static const Color text = Color(0xFF071735);
  static const Color textMuted = Color(0xFF6B7894);
  static const Color border = Color(0xFFE6EDF8);
  static const Color green = Color(0xFF17C98B);
  static const Color orange = Color(0xFFFF7A2F);
  static const Color purple = Color(0xFF7657F6);

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: <Color>[Color(0xFF3F73F6), Color(0xFF04B6D4)],
  );
}

class AppSurfaceCard extends StatelessWidget {
  const AppSurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.margin,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: MobileColors.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: MobileColors.border),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0F2F5B9A),
            blurRadius: 28,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: child,
    );
  }
}

class SoftIconBox extends StatelessWidget {
  const SoftIconBox({
    super.key,
    required this.icon,
    required this.color,
    this.size = 48,
    this.iconSize = 25,
  });

  final IconData icon;
  final Color color;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, color: color, size: iconSize),
    );
  }
}

class GradientActionButton extends StatelessWidget {
  const GradientActionButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: onTap == null ? null : MobileColors.primaryGradient,
        color: onTap == null ? const Color(0xFFD7DFEF) : null,
        borderRadius: BorderRadius.circular(17),
        boxShadow: onTap == null
            ? null
            : const <BoxShadow>[
                BoxShadow(
                  color: Color(0x332D6CF6),
                  blurRadius: 22,
                  offset: Offset(0, 10),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isLoading ? null : onTap,
          borderRadius: BorderRadius.circular(17),
          child: SizedBox(
            height: 58,
            child: Center(
              child: isLoading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.white,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (icon != null) ...<Widget>[
                          Icon(icon, color: Colors.white, size: 24),
                          const SizedBox(width: 12),
                        ],
                        Text(
                          label,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class TopTitleBar extends StatelessWidget {
  const TopTitleBar({
    super.key,
    required this.title,
    this.leading,
    this.actions = const <Widget>[],
  });

  final String title;
  final Widget? leading;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
      child: SizedBox(
        height: 48,
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 48,
              child: Align(alignment: Alignment.centerLeft, child: leading),
            ),
            Expanded(
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: MobileColors.text,
                  fontSize: 23,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            SizedBox(
              width: 84,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: actions,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SmallPill extends StatelessWidget {
  const SmallPill({
    super.key,
    required this.label,
    required this.color,
    this.filled = false,
  });

  final String label;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: filled ? color : color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: color.withValues(alpha: filled ? 0 : 0.22)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: filled ? Colors.white : color,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
