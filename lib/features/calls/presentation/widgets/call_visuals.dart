import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_tokens.dart';
import '../../../../core/network/customer_api.dart';
import 'peer_avatar.dart';

/// Light status-bar icons over the dark call screens.
const callOverlayStyle = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
);

/// Width the backdrop photo is decoded at (it is blurred anyway).
const backdropDecodeWidth = 64;

/// Stronger red than [AppTokens.danger] for the destructive call actions.
const callEndRed = Color(0xFFE5384F);

/// Accept / positive call action.
const callAcceptGreen = AppTokens.good;

/// Full-bleed call backdrop: the peer photo blurred and darkened under a
/// purple/pink wash. Without a usable photo only the wash remains.
class CallBackdrop extends ConsumerWidget {
  const CallBackdrop({required this.photoUrl, super.key});
  final String? photoUrl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final headers = ref.watch(imageAuthHeadersProvider).valueOrNull;
    final url = photoUrl;
    // Its own layer: the animated widgets above must not repaint the blur.
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: AppTokens.background),
          if (url != null && headers != null)
            ClipRect(
              child: ImageFiltered(
                // Decoded tiny and scaled up, so a small sigma gives the same
                // soft look at a fraction of the cost of blurring the full photo.
                imageFilter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                child: Image.network(
                  url,
                  headers: ref
                      .read(customerApiProvider)
                      .authHeadersFor(url, headers),
                  fit: BoxFit.cover,
                  cacheWidth: backdropDecodeWidth,
                  filterQuality: FilterQuality.low,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0x944C1D95),
                  Color(0x80A21CAF),
                  Color(0x949D174D),
                ],
              ),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x80090B18),
                  Color(0x33090B18),
                  Color(0xEE090B18),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Peer avatar with concentric ripple rings that expand and fade. The rings
/// stand still when the system asks for reduced motion or [animate] is off.
class PulseAvatar extends StatefulWidget {
  const PulseAvatar({
    required this.name,
    required this.photoUrl,
    required this.size,
    this.animate = true,
    this.avatarKey,
    super.key,
  });
  final String name;
  final String? photoUrl;
  final double size;
  final bool animate;
  final Key? avatarKey;

  @override
  State<PulseAvatar> createState() => _PulseAvatarState();
}

class _PulseAvatarState extends State<PulseAvatar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  );

  bool _shouldRun(BuildContext context) =>
      widget.animate && !MediaQuery.disableAnimationsOf(context);

  void _sync(BuildContext context) {
    if (_shouldRun(context)) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
      _controller.value = 0.35;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync(context);
  }

  @override
  void didUpdateWidget(PulseAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync(context);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final outer = size * 1.7;
    return RepaintBoundary(
      child: SizedBox(
        width: outer,
        height: outer,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _RipplePainter(
                    animation: _controller,
                    innerRadius: size / 2,
                    outerRadius: outer / 2,
                  ),
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppTokens.violet.withValues(alpha: 0.55),
                    blurRadius: size * 0.35,
                    spreadRadius: size * 0.02,
                  ),
                ],
              ),
              child: PeerAvatar(
                key: widget.avatarKey,
                name: widget.name,
                photoUrl: widget.photoUrl,
                size: size,
                border: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RipplePainter extends CustomPainter {
  _RipplePainter({
    required this.animation,
    required this.innerRadius,
    required this.outerRadius,
  }) : super(repaint: animation);
  final Animation<double> animation;
  final double innerRadius;
  final double outerRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    const rings = 3;
    for (var i = 0; i < rings; i++) {
      final t = (animation.value + i / rings) % 1.0;
      final radius = innerRadius + (outerRadius - innerRadius) * t;
      final fade = math.pow(1 - t, 1.4).toDouble();
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Color.lerp(
          AppTokens.violet,
          AppTokens.pink,
          t,
        )!.withValues(alpha: 0.55 * fade);
      canvas.drawCircle(center, radius, paint);
      final fill = Paint()
        ..color = AppTokens.violet.withValues(alpha: 0.10 * fade);
      canvas.drawCircle(center, radius, fill);
    }
  }

  @override
  bool shouldRepaint(_RipplePainter old) =>
      old.innerRadius != innerRadius || old.outerRadius != outerRadius;
}

/// Small animated equaliser used on audio calls. Static when motion is reduced.
class SoundWave extends StatefulWidget {
  const SoundWave({this.active = true, this.height = 30, super.key});
  final bool active;
  final double height;

  @override
  State<SoundWave> createState() => _SoundWaveState();
}

class _SoundWaveState extends State<SoundWave>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  void _sync(BuildContext context) {
    final run = widget.active && !MediaQuery.disableAnimationsOf(context);
    if (run) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
      _controller.value = 0.2;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync(context);
  }

  @override
  void didUpdateWidget(SoundWave oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync(context);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: SizedBox(
        height: widget.height,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              for (var i = 0; i < 9; i++)
                Container(
                  width: 4,
                  height:
                      widget.height *
                      (0.22 +
                          0.78 *
                              (0.5 +
                                  0.5 *
                                      math.sin(
                                        _controller.value * 2 * math.pi +
                                            i * 0.9,
                                      )) *
                              (1 - (i - 4).abs() / 6)),
                  margin: const EdgeInsets.symmetric(horizontal: 2.5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [AppTokens.pink, AppTokens.violet],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Round call button with a caption. The whole button, caption included, is
/// the tap target and one semantics node.
class CallRoundButton extends StatelessWidget {
  const CallRoundButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.semanticLabel,
    this.size = 56,
    this.background,
    this.gradient,
    this.active = false,
    this.width,
    super.key,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  /// Spoken label; the visible [label] is used when null.
  final String? semanticLabel;
  final double size;
  final Color? background;
  final Gradient? gradient;

  /// Highlights toggles that are switched on (e.g. muted).
  final bool active;

  /// Fixed width of the whole button; its caption scales down to fit.
  final double? width;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final size = width == null ? this.size : math.min(this.size, width! - 8);
    final Color fill =
        background ??
        (active
            ? Colors.white.withValues(alpha: 0.92)
            : Colors.white.withValues(alpha: 0.16));
    final Color iconColor = background == null && active
        ? AppTokens.background
        : Colors.white;
    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      onTap: onTap,
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(size / 2 + 6),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: width ?? size + 16,
                maxWidth: width ?? double.infinity,
                minHeight: 48,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: size,
                      height: size,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: gradient == null ? fill : null,
                        gradient: gradient,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.18),
                        ),
                        boxShadow: background == null && gradient == null
                            ? null
                            : [
                                BoxShadow(
                                  color: (background ?? callAcceptGreen)
                                      .withValues(alpha: 0.45),
                                  blurRadius: 18,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                      ),
                      child: Icon(icon, color: iconColor, size: size * 0.46),
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          shadows: [
                            Shadow(blurRadius: 6, color: Colors.black54),
                          ],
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
    );
  }
}
