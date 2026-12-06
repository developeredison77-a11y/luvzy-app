import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/text/text.dart';
import '../style/app_colors.dart';

/// Global switch for the skeleton shimmer.
///
/// `test/flutter_test_config.dart` sets [animate] to false for the whole test
/// suite so an infinite shimmer cannot make `pumpAndSettle` time out. Tests
/// that exercise the shimmer set it back to true (and restore it).
abstract final class Skeletons {
  static bool animate = true;

  static const period = Duration(milliseconds: 1400);

  /// One clock for the whole app: every shimmer derives its phase from it, so
  /// standalone skeletons on a page sweep in sync.
  static final Stopwatch _clock = Stopwatch()..start();

  static double get _phase =>
      (_clock.elapsedMicroseconds % period.inMicroseconds) /
      period.inMicroseconds;
}

bool _shouldAnimate(BuildContext context) =>
    Skeletons.animate &&
    !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);

class _ShimmerScope extends InheritedWidget {
  const _ShimmerScope({required super.child});

  static bool inGroup(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_ShimmerScope>() != null;

  @override
  bool updateShouldNotify(_ShimmerScope oldWidget) => false;
}

/// Optional group wrapper: every skeleton inside shares ONE shimmer sweep
/// (a single ticker and shader). Skeletons used on their own still shimmer,
/// phase-synced through a shared clock.
class SkeletonShimmer extends StatefulWidget {
  const SkeletonShimmer({required this.child, super.key});

  final Widget child;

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
    final animate = _shouldAnimate(context);
    _sync(animate);
    final child = _ShimmerScope(child: widget.child);
    if (!animate) return child;
    final highlight = AppColors.of(context).textMuted.withValues(alpha: .13);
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
    return SkeletonShimmer(child: child);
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
        color: AppColors.of(context).surfaceHigh,
        shape: circle == true ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle == true ? null : BorderRadius.circular(radius),
      ),
    ),
  );
}

/// A placeholder block while content loads.
class LoadingSkeleton extends StatelessWidget {
  const LoadingSkeleton({
    required this.height,
    this.width,
    this.radius = 10,
    super.key,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) =>
      _Block(width: width, height: height, radius: radius);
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

/// A list row placeholder: circle avatar, [lines] text lines (the last one
/// about 60% wide) and an optional trailing pill. Height comes from content.
class SkeletonListTile extends StatelessWidget {
  const SkeletonListTile({
    this.avatar = 48,
    this.lines = 2,
    this.trailing = false,
    super.key,
  });

  final double avatar;
  final int lines;
  final bool trailing;

  @override
  Widget build(BuildContext context) {
    final count = lines < 1 ? 1 : lines;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SkeletonCircle(size: avatar),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < count; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  if (i == count - 1 && count > 1)
                    const FractionallySizedBox(
                      widthFactor: .6,
                      child: SkeletonLine(),
                    )
                  else
                    const SkeletonLine(),
                ],
              ],
            ),
          ),
          if (trailing) ...[
            const SizedBox(width: 14),
            const LoadingSkeleton(height: 26, width: 56, radius: 13),
          ],
        ],
      ),
    );
  }
}

/// [count] stacked [SkeletonListTile]s sharing one shimmer, announced as
/// "Loading…".
class SkeletonTileList extends StatelessWidget {
  const SkeletonTileList({
    this.count = 5,
    this.avatar = 48,
    this.lines = 2,
    super.key,
  });

  final int count;
  final double avatar;
  final int lines;

  @override
  Widget build(BuildContext context) => Semantics(
    label: appText.commonLoading,
    child: ExcludeSemantics(
      child: SkeletonShimmer(
        child: Column(
          children: [
            for (var i = 0; i < count; i++) ...[
              if (i > 0)
                Divider(height: 1, color: AppColors.of(context).divider),
              SkeletonListTile(avatar: avatar, lines: lines),
            ],
          ],
        ),
      ),
    ),
  );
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
            LoadingSkeleton(height: itemHeight, radius: radius),
          ],
        ],
      ),
    ),
  );
}
