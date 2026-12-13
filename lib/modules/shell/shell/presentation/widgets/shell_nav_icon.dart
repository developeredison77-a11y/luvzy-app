import 'package:flutter/material.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';

/// A glossy bottom-navigation icon: the tab's Material glyph filled with a
/// lavender-to-violet gradient (purple-to-pink and glowing when [selected]),
/// with the small details of the tab drawn on top (the play triangle on Calls,
/// the three dots on Chats). Decorative only: the nav item carries the
/// semantics.
class ShellNavIcon extends StatelessWidget {
  const ShellNavIcon({
    required this.route,
    required this.icon,
    required this.selected,
    this.size = 25,
    super.key,
  });

  /// The tab's route; picks the details drawn over the glyph.
  final String route;

  /// The tab's base glyph.
  final IconData icon;
  final bool selected;
  final double size;

  @override
  Widget build(BuildContext context) {
    final gradient = selected ? Glass.iconGradientSelected : Glass.iconGradient;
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
          ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (bounds) => gradient.createShader(bounds),
            child: Icon(icon, size: size, color: Palette.white),
          ),
          ..._details(),
        ],
      ),
    );
  }

  List<Widget> _details() => switch (route) {
    AppRoutes.calls => [
      Align(
        alignment: const Alignment(-.3, 0),
        child: Icon(
          Icons.play_arrow_rounded,
          size: size * .4,
          color: Glass.iconInk,
        ),
      ),
    ],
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
