import 'package:flutter/material.dart';

import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';

/// The stories rail with no stories to show: a glossy violet folder with
/// hearts on a soft glow, and [message] under it. Drawn in code, no assets.
class StoriesEmptyView extends StatelessWidget {
  const StoriesEmptyView({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) => Column(
    key: const ValueKey('stories-empty'),
    mainAxisSize: MainAxisSize.min,
    children: [
      // The 160 x 66 drawing scaled to 75% for a compact empty rail.
      const ExcludeSemantics(
        child: SizedBox(
          width: 120,
          height: 50,
          child: FittedBox(
            child: SizedBox(
              width: 160,
              height: 66,
              child: CustomPaint(painter: _FolderPainter()),
            ),
          ),
        ),
      ),
      const SizedBox(height: 4),
      Text(
        message,
        textAlign: TextAlign.center,
        style: Styles.quicksandDynamic(
          size: 14,
          weight: FontWeight.w500,
          color: Glass.navLabel,
        ),
      ),
    ],
  );
}

/// A folder (back panel with a tab, a front panel with a heart), a second
/// heart floating at its top right and a violet glow under it.
class _FolderPainter extends CustomPainter {
  const _FolderPainter();

  static const _lavender = Color(0xFFB9A2FF);
  static const _deep = Color(0xFF5A35D8);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    // The folder is 54 x 46 dp, centred, resting on the glow.
    const fw = 54.0;
    const fh = 46.0;
    final left = (w - fw) / 2;
    final top = h - fh - 6;

    // Glow under the folder.
    final glow = Rect.fromCenter(
      center: Offset(w / 2, h - 6),
      width: w,
      height: 22,
    );
    canvas.drawOval(
      glow,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Palette.violet.withValues(alpha: .75),
            Palette.violet.withValues(alpha: 0),
          ],
        ).createShader(glow),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w / 2, h - 6), width: 96, height: 5),
      Paint()
        ..color = Palette.violet.withValues(alpha: .9)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    // Back panel with its tab.
    final back = Path()
      ..moveTo(left + 4, top + 8)
      ..quadraticBezierTo(left + 4, top + 4, left + 8, top + 4)
      ..lineTo(left + 20, top + 4)
      ..quadraticBezierTo(left + 23, top + 4, left + 25, top + 7)
      ..lineTo(left + 27, top + 10)
      ..lineTo(left + fw - 8, top + 10)
      ..quadraticBezierTo(left + fw - 4, top + 10, left + fw - 4, top + 14)
      ..lineTo(left + fw - 4, top + fh - 8)
      ..lineTo(left + 4, top + fh - 8)
      ..close();
    final backRect = Rect.fromLTWH(left, top, fw, fh);
    canvas.drawPath(
      back,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF8E6CFF), _deep],
        ).createShader(backRect),
    );

    // Front panel, slightly tilted forward, with a glossy top edge.
    final front = Path()
      ..moveTo(left + 9, top + 17)
      ..lineTo(left + fw - 1, top + 17)
      ..quadraticBezierTo(left + fw + 1, top + 17, left + fw, top + 20)
      ..lineTo(left + fw - 5, top + fh - 2)
      ..quadraticBezierTo(left + fw - 6, top + fh, left + fw - 9, top + fh)
      ..lineTo(left + 6, top + fh)
      ..quadraticBezierTo(left + 3, top + fh, left + 3, top + fh - 3)
      ..lineTo(left + 6, top + 20)
      ..quadraticBezierTo(left + 6.5, top + 17, left + 9, top + 17)
      ..close();
    canvas.drawShadow(front, _deep, 4, false);
    canvas.drawPath(
      front,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_lavender, Color(0xFF8B5CFF), Color(0xFF6A3FF0)],
          stops: [0, .55, 1],
        ).createShader(backRect),
    );
    canvas.drawLine(
      Offset(left + 9, top + 18),
      Offset(left + fw - 2, top + 18),
      Paint()
        ..color = Colors.white.withValues(alpha: .45)
        ..strokeWidth = 1,
    );

    // Heart on the front panel.
    _heart(canvas, Offset(left + fw / 2 + 1, top + 31), 15, const [
      Color(0xFFE2D2FF),
      Color(0xFFA77BFF),
    ]);

    // A heart floating at the top right.
    _heart(canvas, Offset(left + fw - 1, top + 6), 17, const [
      Color(0xFFD3B6FF),
      Color(0xFFB06CFF),
    ], glow: true);
  }

  /// A heart [width] wide centred on [center], filled top-left to
  /// bottom-right with [colors].
  void _heart(
    Canvas canvas,
    Offset center,
    double width,
    List<Color> colors, {
    bool glow = false,
  }) {
    final s = width / 2;
    final x = center.dx;
    final y = center.dy;
    final path = Path()
      ..moveTo(x, y + s * .9)
      ..cubicTo(
        x - s * 1.25,
        y + s * .05,
        x - s * .85,
        y - s * 1.05,
        x,
        y - s * .4,
      )
      ..cubicTo(
        x + s * .85,
        y - s * 1.05,
        x + s * 1.25,
        y + s * .05,
        x,
        y + s * .9,
      )
      ..close();
    final bounds = path.getBounds();
    if (glow) {
      canvas.drawPath(
        path,
        Paint()
          ..color = Palette.violet.withValues(alpha: .5)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ).createShader(bounds),
    );
    // A small shine on the left lobe.
    canvas.drawCircle(
      Offset(x - s * .45, y - s * .35),
      s * .16,
      Paint()..color = Colors.white.withValues(alpha: .55),
    );
  }

  @override
  bool shouldRepaint(_FolderPainter oldDelegate) => false;
}
