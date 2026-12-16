import 'package:flutter/material.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';

/// A glossy bottom-navigation icon: the tab's Material glyph filled with a
/// lavender-to-violet gradient (purple-to-pink and glowing when [selected]),
/// with the small details of the tab drawn on top (the three dots on Chats). Decorative only: the nav item carries the
/// semantics.
class ShellNavIcon extends StatelessWidget {
  const ShellNavIcon({
    required this.route,
    required this.icon,
    required this.selected,
    this.size = 26,
    super.key,
  });

  /// The tab's route; picks the details drawn over the glyph.
  final String route;

  /// The tab's base glyph.
  final IconData icon;
  final bool selected;
  final double size;

  /// An unselected icon: bright white at the top into soft lavender.
  static const _restGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Palette.white, Color(0xFFCBB8FF)],
  );

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (selected)
            // Soft violet glow behind the selected icon.
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Palette.violet.withValues(alpha: .5),
                    blurRadius: 18,
                    spreadRadius: -4,
                  ),
                ],
              ),
              child: SizedBox.square(dimension: size * .6),
            ),
          _GradientGlyph(
            icon: icon,
            size: size,
            gradient: selected ? Glass.iconGradientSelected : _restGradient,
          ),
          ..._details(),
        ],
      ),
    );
  }

  List<Widget> _details() => switch (route) {
    AppRoutes.chats => [
      Align(
        alignment: const Alignment(-.28, -.12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) SizedBox(width: size * .06),
              DecoratedBox(
                decoration: const BoxDecoration(
                  color: Palette.white,
                  shape: BoxShape.circle,
                ),
                child: SizedBox.square(dimension: size * .09),
              ),
            ],
          ],
        ),
      ),
    ],
    _ => const [],
  };
}

/// [icon] drawn as text whose paint is [gradient] over the icon's box: the
/// same look as a `ShaderMask` (srcIn) over an `Icon`, without the offscreen
/// layer a mask costs on every frame. The nav bar sits over every page, so
/// that layer would be paid on every scroll frame of every page.
class _GradientGlyph extends StatelessWidget {
  const _GradientGlyph({
    required this.icon,
    required this.size,
    required this.gradient,
  });

  final IconData icon;
  final double size;
  final Gradient gradient;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Center(
      child: RichText(
        overflow: TextOverflow.visible,
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: String.fromCharCode(icon.codePoint),
          style: TextStyle(
            inherit: false,
            fontFamily: icon.fontFamily,
            package: icon.fontPackage,
            fontFamilyFallback: icon.fontFamilyFallback,
            fontSize: size,
            height: 1,
            leadingDistribution: TextLeadingDistribution.even,
            foreground: Paint()
              ..shader = gradient.createShader(Rect.fromLTWH(0, 0, size, size)),
          ),
        ),
      ),
    ),
  );
}
