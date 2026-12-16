import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/text/text.dart';
import '../style/palette.dart';

/// Global switch for the skeleton shimmer.
///
/// `test/flutter_test_config.dart` sets [animate] to false for the whole test
/// suite so an infinite shimmer cannot make `pumpAndSettle` time out. Tests
/// that exercise the shimmer set it back to true (and restore it).
abstract final class Skeletons {
  static bool animate = true;

  static const period = Duration(milliseconds: 1400);

  /// The default bone: a translucent lavender that sits on glass cards and
  /// on the page background alike.
  static const glassBone = Color(0x3DA78BFA);

  /// The lighter grey-violet bone of the Home placeholders (and the shell
  /// frame around Home while it loads).
  static const raisedBone = Color(0xFF2E3150);

  /// One clock for the whole app: every shimmer derives its phase from it, so
  /// standalone skeletons on a page sweep in sync.
  static final Stopwatch _clock = Stopwatch()..start();

  /// The color bones paint with here: the enclosing [SkeletonShimmer]'s
  /// `color`, else [glassBone].
  static Color boneColor(BuildContext context) =>
      _ShimmerScope.colorOf(context) ??
      _BonesScope.colorOf(context) ??
      glassBone;

  static double get _phase =>
      (_clock.elapsedMicroseconds % period.inMicroseconds) /
      period.inMicroseconds;
}

bool _shouldAnimate(BuildContext context) =>
    Skeletons.animate &&
    !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);

class _ShimmerScope extends InheritedWidget {
  const _ShimmerScope({required this.color, required super.child});

  /// The bone color the group asked for, or null for the default.
  final Color? color;

  static bool inGroup(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_ShimmerScope>() != null;

  static Color? colorOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ShimmerScope>()?.color;

  @override
  bool updateShouldNotify(_ShimmerScope oldWidget) => color != oldWidget.color;
}

class _BonesScope extends InheritedWidget {
  const _BonesScope({required this.color, required super.child});

  final Color color;

  static Color? colorOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_BonesScope>()?.color;

  @override
  bool updateShouldNotify(_BonesScope oldWidget) => color != oldWidget.color;
}

/// Sets the bone [color] of the standalone skeletons below it (those not in
/// a [SkeletonShimmer] group, which sets its own) without grouping them: each
/// keeps shimmering on its own. For a screen that draws another module's
/// loading view in its own look.
class SkeletonBones extends StatelessWidget {
  const SkeletonBones({required this.color, required this.child, super.key});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => _BonesScope(color: color, child: child);
}

/// Optional group wrapper: every skeleton inside shares ONE shimmer sweep
/// (a single ticker and shader). Skeletons used on their own still shimmer,
/// phase-synced through a shared clock. A group inside another group is
/// transparent: the outer sweep is the only one.
///
/// [color] overrides the bone color of every skeleton inside (and softens
/// the highlight to 10%); null keeps [Skeletons.glassBone].
class SkeletonShimmer extends StatefulWidget {
  const SkeletonShimmer({required this.child, this.color, super.key});

  final Widget child;
  final Color? color;

  @override
  State<SkeletonShimmer> createState() => _SkeletonShimmerState();
}

class _SkeletonShimmerState extends State<SkeletonShimmer>
    with TickerProviderStateMixin {
  final _phase = ValueNotifier<double>(Skeletons._phase);
  Ticker? _ticker;

  void _sync(bool animate) {
    if (animate && _ticker == null) {
      _ticker = createTicker((_) => _phase.value = Skeletons._phase)..start();
    } else if (!animate && _ticker != null) {
      _ticker!.dispose();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_ShimmerScope.inGroup(context)) return widget.child;
    final animate = _shouldAnimate(context);
    _sync(animate);
    final child = _ShimmerScope(color: widget.color, child: widget.child);
    if (!animate) return child;
    final highlight = Palette.eyebrow.withValues(
      alpha: widget.color == null ? .16 : .10,
    );
    return RepaintBoundary(
      child: ValueListenableBuilder<double>(
        valueListenable: _phase,
        child: child,
        builder: (context, phase, child) => ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              highlight.withValues(alpha: 0),
              highlight,
              highlight.withValues(alpha: 0),
            ],
            stops: const [.35, .5, .65],
            transform: _SweepTransform(phase),
          ).createShader(bounds),
          child: child,
        ),
      ),
    );
  }
}

/// Slides the gradient from fully left of the box to fully right of it.
class _SweepTransform extends GradientTransform {
  const _SweepTransform(this.phase);

  final double phase;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * (phase * 3 - 1.5), 0, 0);
}

/// Wraps a primitive: inside a [SkeletonShimmer] it is a plain block,
/// otherwise it shimmers on its own, phase-synced via the shared clock.
class _Shimmering extends StatelessWidget {
  const _Shimmering({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (_ShimmerScope.inGroup(context) || !_shouldAnimate(context)) {
      return child;
    }
    return SkeletonShimmer(color: _BonesScope.colorOf(context), child: child);
  }
}

class _Block extends StatelessWidget {
  const _Block({this.width, this.height, required this.radius, this.circle});

  final double? width;
  final double? height;
  final double radius;
  final bool? circle;

  @override
  Widget build(BuildContext context) => _Shimmering(
    child: Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Skeletons.boneColor(context),
        shape: circle == true ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle == true ? null : BorderRadius.circular(radius),
      ),
    ),
  );
}

/// A circular placeholder (avatar).
class SkeletonCircle extends StatelessWidget {
  const SkeletonCircle({required this.size, super.key});

  final double size;

  @override
  Widget build(BuildContext context) =>
      _Block(width: size, height: size, radius: size / 2, circle: true);
}

/// A rounded text-line placeholder.
class SkeletonLine extends StatelessWidget {
  const SkeletonLine({this.width, this.height = 12, super.key});

  final double? width;
  final double height;

  @override
  Widget build(BuildContext context) =>
      _Block(width: width, height: height, radius: height / 2);
}

/// [count] stacked card placeholders, announced as "Loading…".
class SkeletonList extends StatelessWidget {
  const SkeletonList({
    this.count = 3,
    this.itemHeight = 150,
    this.radius = 22,
    super.key,
  });

  final int count;
  final double itemHeight;
  final double radius;

  @override
  Widget build(BuildContext context) => Semantics(
    label: appText.commonLoading,
    child: SkeletonShimmer(
      child: Column(
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            _Block(height: itemHeight, radius: radius),
          ],
        ],
      ),
    ),
  );
}
