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

/// Three dots that fade in and out one after another, left to right.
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

  /// Each dot pulses during its own slice of the cycle, staggered by a third.
  late final List<Animation<double>> _opacities = List.generate(3, (index) {
    final start = index / 3 * 0.6;
    return TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: ProgressiveDotLoader.restOpacity, end: 1),
        weight: 1,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1, end: ProgressiveDotLoader.restOpacity),
        weight: 1,
      ),
    ]).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Interval(start, start + 0.4, curve: Curves.easeInOut),
      ),
    );
  });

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
