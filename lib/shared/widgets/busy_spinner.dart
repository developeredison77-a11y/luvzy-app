import 'package:flutter/material.dart';

import '../style/palette.dart';

/// A compact spinner for use inside buttons and other small surfaces.
///
/// [color] defaults to [Palette.white]: it reads well on the brand gradient
/// and on the dark LUVZY surfaces. Pass [Palette.violet] on a light surface.
class BusySpinner extends StatelessWidget {
  const BusySpinner({
    this.size = 18,
    this.strokeWidth = 2.2,
    this.color,
    super.key,
  });

  final double size;
  final double strokeWidth;
  final Color? color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CircularProgressIndicator(
      strokeWidth: strokeWidth,
      strokeCap: StrokeCap.round,
      color: color ?? Palette.white,
    ),
  );
}

/// Lays out [idle] invisibly while [busy], so the button keeps its exact
/// size, and crossfades a [BusySpinner] (plus [busyLabel] when it fits) over
/// it.
class BusyContent extends StatelessWidget {
  const BusyContent({
    required this.idle,
    required this.busy,
    required this.style,
    this.busyLabel,
    this.spinnerColor,
    super.key,
  });

  final Widget idle;
  final bool busy;
  final TextStyle style;
  final String? busyLabel;
  final Color? spinnerColor;

  static const _fade = Duration(milliseconds: 180);

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final duration = reduce ? Duration.zero : _fade;
    return Stack(
      alignment: Alignment.center,
      children: [
        AnimatedOpacity(opacity: busy ? 0 : 1, duration: duration, child: idle),
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedSwitcher(
              duration: duration,
              child: busy
                  ? Center(
                      key: const ValueKey('busy'),
                      child: _overlay(context),
                    )
                  : const SizedBox.shrink(key: ValueKey('idle')),
            ),
          ),
        ),
      ],
    );
  }

  Widget _overlay(BuildContext context) {
    final spinner = BusySpinner(
      size: 16,
      strokeWidth: 2,
      color: spinnerColor ?? style.color,
    );
    final text = busyLabel;
    if (text == null || text.isEmpty) return spinner;
    return LayoutBuilder(
      builder: (context, box) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          maxLines: 1,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        final needed = 16 + 8 + painter.width;
        painter.dispose();
        if (needed > box.maxWidth) return spinner;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            spinner,
            const SizedBox(width: 8),
            Text(text, maxLines: 1, style: style),
          ],
        );
      },
    );
  }
}
