import 'dart:ui';

import 'package:flutter/material.dart';

import '../../style/glass.dart';

/// A fixed bar (header, bottom navigation): translucent dark glass with a
/// violet hairline on one edge. [blur] adds a real backdrop blur: enable it
/// only when content scrolls under the bar.
class GlassBar extends StatelessWidget {
  const GlassBar({
    required this.child,
    this.top = false,
    this.blur = false,
    super.key,
  });

  final Widget child;

  /// The hairline is on the top edge (a bottom bar); otherwise on the bottom.
  final bool top;
  final bool blur;

  @override
  Widget build(BuildContext context) {
    const side = BorderSide(color: Glass.hairline);
    final bar = DecoratedBox(
      decoration: BoxDecoration(
        color: Glass.barFill,
        border: top ? const Border(top: side) : const Border(bottom: side),
      ),
      child: child,
    );
    if (!blur) return bar;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: bar,
      ),
    );
  }
}
