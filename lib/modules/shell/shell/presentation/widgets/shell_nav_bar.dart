import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_dimens.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import 'shell_nav_icon.dart';
import 'shell_tabs.dart';

/// The bottom navigation: a floating glass pill with the tabs, the selected
/// one highlighted. No counts on the icons. Each tab is at
/// least 48 dp tall.
///
/// With a [center] (the boy's Random Call button) the pill rises into a
/// round hump in the middle and the button sits in it, raised above the
/// tabs, with the tabs split evenly on both sides. Without one (girls) the
/// pill is flat.
class ShellNavBar extends StatelessWidget {
  const ShellNavBar({
    required this.selected,
    required this.onSelected,
    this.showEarnings = false,
    this.showDiscover = true,
    this.center,
    super.key,
  });

  /// Index into [shellTabs], or -1 when no tab is selected.
  final int selected;
  final ValueChanged<String> onSelected;

  /// The Earnings tab is for hosts only; it stays hidden while the role is
  /// unknown.
  final bool showEarnings;

  /// Discover (Explore) is for boys; girls do not get the tab.
  final bool showDiscover;

  /// The raised middle action (the boy's Random Call button), or null for a
  /// flat bar.
  final Widget? center;

  /// Height of the pill (the tabs' row).
  static const pillHeight = 80.0;

  /// Where the middle button's centre sits, measured down from the pill's
  /// top edge: its ring starts at the top edge and clears the bottom one.
  static const centerDrop = 38.0;

  /// Radius of the hump the pill grows around the middle button (its ring
  /// plus a narrow dark gap), centred on the button.
  static const humpRadius = 46.0;

  /// How far the hump rises above the pill. It is drawn over the bottom of
  /// the page (outside the bar's box), so the page runs down to the pill
  /// instead of stopping in a straight line above the hump. The button
  /// itself stays inside the box, so all of it takes taps.
  static const humpRise = humpRadius - centerDrop;

  /// Width kept free in the middle of the tab row for [center], and on
  /// narrow phones (under 360 dp).
  static const centerSlot = 92.0;
  static const centerSlotNarrow = 84.0;

  /// Below this width the labels and the middle slot get smaller, so every
  /// label keeps the same size and the tabs keep their air.
  static const narrowWidth = 360.0;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final center = this.center;
    final narrow = MediaQuery.sizeOf(context).width < narrowWidth;
    final visible = [
      for (var i = 0; i < shellTabs.length; i++)
        if ((showEarnings || shellTabs[i].route != AppRoutes.earnings) &&
            (showDiscover || shellTabs[i].route != AppRoutes.explore))
          i,
    ];
    Widget item(int i) => Expanded(
      child: _NavItem(
        tab: shellTabs[i],
        label: shellTabs[i].label(text),
        labelSize: narrow ? 11.5 : 13,
        selected: selected == i,
        onTap: () => onSelected(shellTabs[i].route),
      ),
    );
    final half = (visible.length / 2).ceil();
    final row = Row(
      children: [
        if (center == null)
          for (final i in visible) item(i)
        else ...[
          for (final i in visible.take(half)) item(i),
          SizedBox(width: narrow ? centerSlotNarrow : centerSlot),
          for (final i in visible.skip(half)) item(i),
        ],
      ],
    );
    // A bar of fixed height: its labels grow with the text size only up to
    // 115%, then shrink to fit.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
          child: SizedBox(
            height: pillHeight,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _PillPainter(hump: center != null),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: row,
                    ),
                  ),
                ),
                if (center != null)
                  Positioned(
                    left: 0,
                    right: 0,
                    // The button is centred on the hump's centre.
                    top: centerDrop - _centerRadius,
                    child: Center(child: center),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Radius of the middle button (its ring, 76 dp across).
  static const _centerRadius = 38.0;
}

/// The pill: deep violet glass with a top sheen, a lit lavender-to-pink rim
/// with a soft glow, and violet light spilling on the page below it. With
/// [hump] it rises around the middle button.
class _PillPainter extends CustomPainter {
  const _PillPainter({required this.hump});

  final bool hump;

  static const _radius = 32.0;

  /// Radius of the curves that blend the hump into the pill's top edge.
  static const _fillet = 12.0;

  /// The lit rim: lavender at the ends, pink in the middle.
  static const _rim = LinearGradient(
    colors: [
      Color(0xFFB794F6),
      Color(0xFFE9D5FF),
      Color(0xFFF0ABFC),
      Color(0xFFE9D5FF),
      Color(0xFFB794F6),
    ],
  );

  /// The pill outline, clockwise from the top-left corner. The hump is an
  /// arc of a circle centred [ShellNavBar.centerDrop] below the top edge,
  /// joined to the edge by two small concave curves so the bar flows into it
  /// without corners.
  Path _shape(Size size) {
    final w = size.width;
    final h = size.height;
    const r = Radius.circular(_radius);
    final path = Path()..moveTo(_radius, 0);
    if (hump) {
      final cx = w / 2;
      const big = ShellNavBar.humpRadius;
      const drop = ShellNavBar.centerDrop;
      const f = _fillet;
      // The fillet circle (centre f above the edge) touches the top edge and
      // the hump circle.
      final reach = math.sqrt((big + f) * (big + f) - (drop + f) * (drop + f));
      const share = big / (big + f);
      final onHump = Offset(reach * share, drop - (drop + f) * share);
      path
        ..lineTo(cx - reach, 0)
        ..arcToPoint(
          Offset(cx - onHump.dx, onHump.dy),
          radius: const Radius.circular(f),
          clockwise: false,
        )
        ..arcToPoint(
          Offset(cx + onHump.dx, onHump.dy),
          radius: const Radius.circular(big),
        )
        ..arcToPoint(
          Offset(cx + reach, 0),
          radius: const Radius.circular(f),
          clockwise: false,
        );
    }
    return path
      ..lineTo(w - _radius, 0)
      ..arcToPoint(Offset(w, _radius), radius: r)
      ..lineTo(w, h - _radius)
      ..arcToPoint(Offset(w - _radius, h), radius: r)
      ..lineTo(_radius, h)
      ..arcToPoint(Offset(0, h - _radius), radius: r)
      ..lineTo(0, _radius)
      ..arcToPoint(const Offset(_radius, 0), radius: r)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final shape = _shape(size);
    final bounds = shape.getBounds();
    final w = size.width;
    final h = size.height;

    // Light spilling on the page under the bar: violet, pinker in the middle.
    canvas.drawOval(
      Rect.fromLTRB(w * .08, h - 10, w * .92, h + 12),
      Paint()
        ..color = Palette.purple.withValues(alpha: .45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w / 2, h + 2), width: w * .4, height: 18),
      Paint()
        ..color = Palette.pink.withValues(alpha: .35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );

    // The glass body.
    canvas.drawPath(
      shape,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xF5261B57), Color(0xF5120C2F)],
        ).createShader(bounds),
    );
    // Sheen across the upper half.
    canvas.drawPath(
      shape,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x1FFFFFFF), Color(0x00FFFFFF)],
          stops: [0, .55],
        ).createShader(bounds),
    );

    // The rim: a soft glow, then the lit edge itself.
    canvas.drawPath(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = Palette.violet.withValues(alpha: .45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawPath(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..shader = _rim.createShader(bounds),
    );
  }

  @override
  bool shouldRepaint(_PillPainter oldDelegate) => oldDelegate.hump != hump;
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.tab,
    required this.label,
    required this.labelSize,
    required this.selected,
    required this.onTap,
  });

  final ShellTab tab;
  final String label;
  final double labelSize;
  final bool selected;
  final VoidCallback onTap;

  /// The short bar under the selected label.
  static const indicatorKey = ValueKey('nav-selected-indicator');

  /// Label of an unselected tab: near-white lavender.
  static const _labelColor = Color(0xFFE4DCFF);

  @override
  Widget build(BuildContext context) {
    final color = selected ? Palette.white : _labelColor;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppDimens.minTapTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ShellNavIcon(
                  route: tab.route,
                  icon: tab.icon,
                  selected: selected,
                ),
                const SizedBox(height: 4),
                // Shrinks (rather than overflows) on narrow bars and at large
                // text sizes.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: Styles.quicksandDynamic(
                      size: labelSize,
                      weight: selected ? FontWeight.w700 : FontWeight.w600,
                      color: color,
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                _Indicator(selected: selected),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A 32 x 4 pink-to-magenta bar with a pink glow under the selected label. An
/// unselected item keeps the same (empty) space, so the bar never changes
/// height.
class _Indicator extends StatelessWidget {
  const _Indicator({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 4,
    child: selected
        // A real bar: an empty box inside a Flexible collapses to zero width
        // and leaves only the glow. Shrinks on very narrow tabs.
        ? Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints.tightFor(width: 32, height: 4),
              child: DecoratedBox(
                key: _NavItem.indicatorKey,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFF472B6), Color(0xFFD946EF)],
                  ),
                  borderRadius: BorderRadius.circular(2),
                  boxShadow: [
                    BoxShadow(
                      color: Palette.pink.withValues(alpha: .75),
                      blurRadius: 10,
                    ),
                  ],
                ),
              ),
            ),
          )
        : null,
  );
}
