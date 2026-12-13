import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/text/text.dart';
import '../style/app_colors.dart';
import '../style/glass.dart';
import '../style/palette.dart';
import '../style/text_styles.dart';
import 'glass/glass_card.dart';

const _lavender = Color(0xFFD9C7FF);
const _accentGradient = LinearGradient(colors: [Palette.violet, Palette.pink]);

/// The "Network Not Available" screen: an illustration, a title, a message,
/// a Retry pill and a glass card of quick tips. Shown in place of a page
/// whose first load failed because there is no connection. It is a plain
/// column, so it sits inside a page's scrolling body.
class NetworkUnavailableView extends StatelessWidget {
  const NetworkUnavailableView({required this.onRetry, super.key});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final colors = AppColors.of(context);
    final titleStyle = Styles.quicksandDynamic(
      size: 27,
      weight: FontWeight.w700,
      height: 1.2,
    );
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 24),
          const Center(child: _NetworkIllustration()),
          const SizedBox(height: 20),
          Semantics(
            header: true,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${text.networkUnavailableTitleLead} ',
                    style: titleStyle.copyWith(color: colors.textPrimary),
                  ),
                  TextSpan(
                    text: text.networkUnavailableTitleAccent,
                    style: titleStyle.copyWith(
                      foreground: Paint()
                        ..shader = _accentGradient.createShader(
                          const Rect.fromLTWH(0, 0, 150, 34),
                        ),
                    ),
                  ),
                ],
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            text.networkUnavailableMessage,
            textAlign: TextAlign.center,
            style: Styles.quicksand16.copyWith(color: colors.textMuted),
          ),
          const SizedBox(height: 26),
          Center(child: _RetryPill(onPressed: onRetry)),
          const SizedBox(height: 26),
          const _QuickTips(),
        ],
      ),
    );
  }
}

/// A big Wi-Fi symbol with a crossed badge, a tilted orbit with a few dots
/// and a glowing platform. Built from widgets and one painter, no assets.
class _NetworkIllustration extends StatelessWidget {
  const _NetworkIllustration();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: 220,
      height: 170,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            bottom: 8,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.all(Radius.elliptical(80, 7)),
                color: Palette.violet.withValues(alpha: .55),
                boxShadow: [
                  BoxShadow(
                    color: Palette.violet.withValues(alpha: .6),
                    blurRadius: 22,
                    spreadRadius: 4,
                  ),
                ],
              ),
              child: const SizedBox(width: 150, height: 8),
            ),
          ),
          const Positioned.fill(child: CustomPaint(painter: _OrbitPainter())),
          Positioned(
            top: 6,
            child: ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: (bounds) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [_lavender, Palette.purple],
              ).createShader(bounds),
              child: const Icon(Icons.wifi_rounded, size: 132),
            ),
          ),
          Positioned(
            right: 52,
            bottom: 34,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Palette.violet, Palette.purple],
                ),
                boxShadow: [
                  BoxShadow(
                    color: Palette.violet.withValues(alpha: .55),
                    blurRadius: 14,
                  ),
                ],
              ),
              child: const SizedBox(
                width: 44,
                height: 44,
                child: Icon(
                  Icons.close_rounded,
                  size: 28,
                  color: Palette.white,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// A thin tilted ellipse with four small dots on it.
class _OrbitPainter extends CustomPainter {
  const _OrbitPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(size.width / 2, size.height * .52)
      ..rotate(-0.12);
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: size.width,
      height: size.height * .36,
    );
    canvas.drawOval(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..color = Palette.violet.withValues(alpha: .6),
    );
    final dot = Paint()..color = Palette.violet;
    final rx = rect.width / 2;
    final ry = rect.height / 2;
    for (final (angle, radius) in const [
      (-2.0, 3.0),
      (-1.1, 2.2),
      (2.2, 2.6),
      (0.7, 3.0),
    ]) {
      canvas.drawCircle(
        Offset(rx * math.cos(angle), ry * math.sin(angle)),
        radius,
        dot,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OrbitPainter oldDelegate) => false;
}

/// A stadium pill with a violet gradient border and soft glow, about 60% of
/// the width (200 to 360 dp).
class _RetryPill extends StatelessWidget {
  const _RetryPill({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final available = constraints.maxWidth;
      final width = (available * .6).clamp(200.0, 360.0).clamp(0.0, available);
      return DecoratedBox(
        // The glow sits outside the Material, which clips its ink.
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Glass.pillRadius),
          boxShadow: Glass.glow(alpha: .45, blur: 24),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Glass.pillRadius),
            gradient: Palette.gradient,
          ),
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: Material(
              color: Palette.background,
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onPressed,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: width - 4,
                    minHeight: 52,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 10,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.refresh_rounded,
                          size: 24,
                          color: Palette.white,
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            appText.commonActionRetry,
                            style: Styles.quicksand17Bold.copyWith(
                              color: Palette.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _QuickTips extends StatelessWidget {
  const _QuickTips();

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final muted = AppColors.of(context).textMuted;
    return GlassCard(
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(child: _SignalIcon()),
            const SizedBox(width: 14),
            const VerticalDivider(
              width: 1,
              thickness: 1,
              color: Glass.hairline,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    text.networkUnavailableTipsTitle,
                    style: Styles.quicksand16Bold,
                  ),
                  const SizedBox(height: 6),
                  _Tip(text.networkUnavailableTipData, muted),
                  const SizedBox(height: 4),
                  _Tip(text.networkUnavailableTipSignal, muted),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SignalIcon extends StatelessWidget {
  const _SignalIcon();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: 52,
      height: 52,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (bounds) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Palette.violet, Palette.purple],
            ).createShader(bounds),
            child: const Icon(Icons.signal_cellular_alt_rounded, size: 52),
          ),
          const Positioned(
            right: 0,
            bottom: 2,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Palette.background,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.error_rounded, size: 20, color: Palette.violet),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Tip extends StatelessWidget {
  const _Tip(this.label, this.color);

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Padding(
        padding: EdgeInsets.only(top: 1),
        child: Icon(
          Icons.check_circle_rounded,
          size: 18,
          color: Palette.violet,
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(label, style: Styles.quicksand13.copyWith(color: color)),
      ),
    ],
  );
}
