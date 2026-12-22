import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../domain/entities/referral_summary.dart';

/// The invite link as a scannable QR code: dark modules on a white square
/// with the 4-module quiet zone phone cameras need, [side] logical pixels.
class ReferralQrCode extends StatelessWidget {
  const ReferralQrCode({required this.qr, this.side = 200, super.key});

  /// Quiet zone around the matrix, in modules.
  static const quietZone = 4;

  final ReferralQr qr;
  final double side;

  @override
  Widget build(BuildContext context) {
    if (!qr.isValid) return const SizedBox.shrink();
    return Semantics(
      image: true,
      label: appText.referralsQrLabel,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: side,
        child: RepaintBoundary(
          child: CustomPaint(painter: ReferralQrPainter(qr)),
        ),
      ),
    );
  }
}

/// Paints [qr] on white with the quiet zone. White and black stay fixed in
/// every theme so the code scans.
class ReferralQrPainter extends CustomPainter {
  const ReferralQrPainter(this.qr);

  final ReferralQr qr;

  @override
  void paint(Canvas canvas, Size size) {
    final modules = qr.size + ReferralQrCode.quietZone * 2;
    final cell = size.shortestSide / modules;
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final dark = Paint()
      ..color = Colors.black
      ..isAntiAlias = false;
    for (var y = 0; y < qr.size; y++) {
      final row = qr.rows[y];
      for (var x = 0; x < qr.size; x++) {
        if (row.codeUnitAt(x) != 0x31) continue;
        final left = (x + ReferralQrCode.quietZone) * cell;
        final top = (y + ReferralQrCode.quietZone) * cell;
        // A hair of overlap keeps neighbouring modules gap-free.
        canvas.drawRect(Rect.fromLTWH(left, top, cell + 0.5, cell + 0.5), dark);
      }
    }
  }

  @override
  bool shouldRepaint(ReferralQrPainter oldDelegate) => oldDelegate.qr != qr;
}
