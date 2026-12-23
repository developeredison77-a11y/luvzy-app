import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/text/text.dart';
import '../style/palette.dart';
import 'app_header_base.dart';

/// Shown on `/boot` while the stored session is checked.
class BootView extends StatelessWidget {
  const BootView({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Semantics(
        label: appText.commonLoading,
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LuvzyWordmark(width: 160, height: 44),
            SizedBox(height: 28),
            ProgressiveDotLoader(),
          ],
        ),
      ),
    ),
  );
}

/// Three dots that light up one after another, left to right, as one
/// continuous rolling wave: some dot is always brightening, with no pause
/// between cycles, until the loader is replaced.
///
/// One controller drives all three dots through [FadeTransition]s, so each
/// frame only repaints three small opacity layers (no rebuilds). The
/// background stays transparent. With reduced motion the dots stay still.
class ProgressiveDotLoader extends StatefulWidget {
  const ProgressiveDotLoader({
    this.color = Palette.lilac,
    this.dotSize = 9,
    this.spacing = 8,
    super.key,
  });

  final Color color;
  final double dotSize;
  final double spacing;

  /// One full left-to-right cycle.
  static const period = Duration(milliseconds: 1200);

  /// Opacity of a dot between its pulses.
  static const restOpacity = 0.25;

  @override
  State<ProgressiveDotLoader> createState() => _ProgressiveDotLoaderState();
}

class _ProgressiveDotLoaderState extends State<ProgressiveDotLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: ProgressiveDotLoader.period,
  );

  /// Each dot follows the same periodic wave, a third of a cycle behind the
  /// dot on its left (peaks at 1/6, 1/2 and 5/6 of the cycle). The wave is
  /// periodic, so the end of one cycle flows into the next without a jump.
  late final List<Animation<double>> _opacities = List.generate(
    3,
    (index) => _controller.drive(_DotWave(peak: (index + 0.5) / 3)),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) {
      _controller
        ..stop()
        ..value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final dot = DecoratedBox(
      decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
      child: SizedBox.square(dimension: widget.dotSize),
    );
    return RepaintBoundary(
      child: Row(
        key: const ValueKey('progressive-dot-loader'),
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) SizedBox(width: widget.spacing),
            reduce
                ? Opacity(opacity: 0.6, child: dot)
                : FadeTransition(opacity: _opacities[i], child: dot),
          ],
        ],
      ),
    );
  }
}

/// Opacity of one dot over a cycle: a smooth periodic pulse that is brightest
/// at [peak] and rests at [ProgressiveDotLoader.restOpacity] half a cycle
/// away. Squaring the raised cosine narrows the pulse so it reads as a
/// highlight travelling across the dots.
class _DotWave extends Animatable<double> {
  const _DotWave({required this.peak});

  final double peak;

  @override
  double transform(double t) {
    final raised = (1 + math.cos(2 * math.pi * (t - peak))) / 2;
    const rest = ProgressiveDotLoader.restOpacity;
    return rest + (1 - rest) * raised * raised;
  }
}
