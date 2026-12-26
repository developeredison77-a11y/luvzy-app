import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/auth_network_image.dart';

/// The matched host's photo inside a softly glowing ring whose magenta arc
/// runs down to zero, with the seconds left as a big digit on the photo.
///
/// The arc eases linearly through each second (the value for the second that
/// is showing runs to the value of the next one), so it reaches empty exactly
/// when the countdown ends. No free-running controller: the arc and digit only
/// animate when [secondsLeft] changes.
class MatchCountdownRing extends StatelessWidget {
  const MatchCountdownRing({
    required this.secondsLeft,
    required this.total,
    required this.photoUrl,
    this.size,
    super.key,
  });

  final int secondsLeft;
  final int total;
  final String photoUrl;

  /// Side of the square; null uses 220.
  final double? size;

  @override
  Widget build(BuildContext context) {
    final side = size ?? 220;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final safeTotal = math.max(1, total);
    final from = (secondsLeft / safeTotal).clamp(0.0, 1.0);
    final to = ((secondsLeft - 1) / safeTotal).clamp(0.0, 1.0);
    final photo = side * 0.74;
    final label = appText.callsRandomConnectingIn(secondsLeft);

    return Semantics(
      liveRegion: true,
      label: label,
      child: ExcludeSemantics(
        child: SizedBox.square(
          dimension: side,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: from, end: to),
                    duration: reduce
                        ? Duration.zero
                        : const Duration(seconds: 1),
                    curve: Curves.linear,
                    builder: (context, fraction, _) => CustomPaint(
                      painter: _RingPainter(reduce ? from : fraction),
                    ),
                  ),
                ),
              ),
              SizedBox.square(
                dimension: photo,
                child: ClipOval(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      AuthNetworkImage(
                        url: photoUrl,
                        decodeSize: Size.square(photo),
                        fallback: const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Palette.surface3, Palette.surface2],
                            ),
                          ),
                        ),
                      ),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            colors: [Color(0x66090B18), Color(0x14090B18)],
                          ),
                        ),
                      ),
                      Center(
                        child: AnimatedSwitcher(
                          duration: reduce
                              ? Duration.zero
                              : const Duration(milliseconds: 380),
                          switchInCurve: Curves.easeOutBack,
                          switchOutCurve: Curves.easeIn,
                          transitionBuilder: (child, animation) =>
                              FadeTransition(
                                opacity: animation,
                                child: ScaleTransition(
                                  scale: Tween<double>(
                                    begin: 0.6,
                                    end: 1,
                                  ).animate(animation),
                                  child: child,
                                ),
                              ),
                          child: Text(
                            '$secondsLeft',
                            key: ValueKey(secondsLeft),
                            style:
                                Styles.quicksandDynamic(
                                  size: photo * 0.5,
                                  weight: FontWeight.w700,
                                  color: Palette.white,
                                  height: 1,
                                ).copyWith(
                                  shadows: const [
                                    Shadow(
                                      color: Color(0x88000000),
                                      blurRadius: 16,
                                    ),
                                  ],
                                ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.fraction);

  /// Share of the arc left, 1 (full) to 0.
  final double fraction;

  // Paints are shared by every frame; only the halo shader depends on the
  // size, so it is rebuilt when the size changes.
  static final _halo = Paint();
  static Size? _haloSize;
  static final _track = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3
    ..color = Palette.white.withAlpha(40);
  static final _glow = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 9
    ..color = Palette.pink.withAlpha(46);
  static final _arc = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 4
    ..color = Palette.pink;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final outer = size.shortestSide / 2;
    final photoR = size.shortestSide * 0.74 / 2;
    final ringR = (photoR + outer) / 2 + 2;

    // Soft halo behind the ring.
    if (_haloSize != size) {
      _haloSize = size;
      _halo.shader = RadialGradient(
        colors: [
          Palette.pink.withAlpha(90),
          Palette.violet.withAlpha(34),
          Palette.violet.withAlpha(0),
        ],
        stops: const [0.78, 0.9, 1.0],
      ).createShader(Rect.fromCircle(center: c, radius: outer));
    }
    canvas.drawCircle(c, outer, _halo);

    // Faint full track.
    canvas.drawCircle(c, ringR, _track);

    if (fraction <= 0) return;
    final rect = Rect.fromCircle(center: c, radius: ringR);
    final sweep = 2 * math.pi * fraction;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(-math.pi / 2);
    canvas.translate(-c.dx, -c.dy);
    // Wide, faint underlay fakes the glow without a blur filter.
    canvas.drawArc(rect, 0, sweep, false, _glow);
    canvas.drawArc(rect, 0, sweep, false, _arc);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.fraction != fraction;
}
