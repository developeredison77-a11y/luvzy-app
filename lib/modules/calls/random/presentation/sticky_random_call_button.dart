import 'package:flutter/material.dart';

import '../../../../core/text/text.dart';
import '../../../../shared/style/app_colors.dart';
import '../../../../shared/style/glass.dart';
import '../../../../shared/style/palette.dart';
import '../../../../shared/style/text_styles.dart';
import '../../../../shared/widgets/busy_spinner.dart';
import '../../../../shared/widgets/skeletons.dart';
import 'random_call_action.dart';

/// The round sticky button's circle size, the space between the circle and
/// its label, and the largest text scale the label follows.
const double roundRandomCallDiameter = 60;
const double roundRandomCallGap = 6;
const double roundRandomCallMaxTextScale = 1.3;

// An explicit line height, so the reserve the shell measures matches the
// label as drawn (the page's default text style would add its own).
TextStyle _roundLabelStyle() =>
    Styles.quicksand13Bold.copyWith(letterSpacing: .2, height: 1.3);

/// Height of the round sticky button (circle, gap and one label line) at the
/// current text scale.
double roundRandomCallHeight(BuildContext context) {
  final painter = TextPainter(
    text: TextSpan(text: 'Ag', style: _roundLabelStyle()),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(
      context,
    ).clamp(maxScaleFactor: roundRandomCallMaxTextScale),
    maxLines: 1,
  )..layout();
  final height = roundRandomCallDiameter + roundRandomCallGap + painter.height;
  painter.dispose();
  return height.ceilToDouble();
}

/// The floating round "Start Random Call" button: a 60 dp gradient circle
/// with its label underneath, the same on every page. Shows only for a
/// member who may start random calls and while [visible] (the shell hides
/// it on the Calls tab, forms and while the keyboard is open); fades and
/// slides in and out.
///
/// With [placeholder], a bone circle and label bar of the same size stand in
/// while the button is [visible] but the member is not known to be eligible
/// yet (the profile is still loading). The real button replaces them in
/// place with a short fade, without the slide.
class StickyRandomCallButton extends StatelessWidget {
  const StickyRandomCallButton({
    required this.visible,
    required this.readRole,
    this.placeholder = false,
    super.key,
  });

  final bool visible;

  /// See [RandomCallAction.readRole].
  final String? Function() readRole;

  /// Show the loading placeholder until the button is eligible.
  final bool placeholder;

  @override
  Widget build(BuildContext context) => RandomCallAction(
    readRole: readRole,
    builder: (context, view) {
      final real = visible && view.eligible;
      final bones = visible && !view.eligible && placeholder;
      return AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, .6),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        ),
        child: real || bones
            ? _Slot(
                key: const ValueKey('sticky-random-call-slot'),
                child: real
                    ? _RoundRandomCall(
                        key: const ValueKey('sticky-random-call'),
                        view: view,
                      )
                    : const _RoundRandomCallPlaceholder(
                        key: ValueKey('sticky-random-call-placeholder'),
                      ),
              )
            : const SizedBox.shrink(key: ValueKey('sticky-random-call-none')),
      );
    },
  );
}

/// Holds the placeholder and the real button in one place: the swap between
/// them is a short fade in the same spot (the slide belongs to the slot
/// appearing).
class _Slot extends StatelessWidget {
  const _Slot({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 150),
    child: child,
  );
}

/// Bones for the round button: the circle, the gap and a label bar in a slot
/// as high as the real label line, so nothing moves when the real button
/// arrives. Not focusable, not tappable.
class _RoundRandomCallPlaceholder extends StatelessWidget {
  const _RoundRandomCallPlaceholder({super.key});

  static const double _barWidth = 128;
  static const double _barHeight = 12;

  @override
  Widget build(BuildContext context) {
    final labelSlot =
        roundRandomCallHeight(context) -
        roundRandomCallDiameter -
        roundRandomCallGap;
    return ExcludeSemantics(
      child: IgnorePointer(
        child: SkeletonShimmer(
          color: Skeletons.raisedBone,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SkeletonCircle(size: roundRandomCallDiameter),
                const SizedBox(height: roundRandomCallGap),
                SizedBox(
                  height: labelSlot,
                  child: const Center(
                    child: SkeletonLine(width: _barWidth, height: _barHeight),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The round sticky button: a gradient circle with the video icon and the
/// label underneath. The circle and label are one tap target; a press
/// shrinks and darkens the circle slightly. While a call is being placed the
/// circle shows a spinner and taps are ignored.
class _RoundRandomCall extends StatefulWidget {
  const _RoundRandomCall({required this.view, super.key});

  final RandomCallView view;

  @override
  State<_RoundRandomCall> createState() => _RoundRandomCallState();
}

class _RoundRandomCallState extends State<_RoundRandomCall> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  void didUpdateWidget(covariant _RoundRandomCall oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A call started from elsewhere disables the button mid-press.
    if (widget.view.start == null) _pressed = false;
  }

  @override
  Widget build(BuildContext context) {
    final view = widget.view;
    final start = view.start;
    final enabled = start != null;
    final text = appText;
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 120);
    return Semantics(
      button: true,
      enabled: enabled,
      label: view.busy
          ? '${text.randomCallStickyLabel}, ${text.commonLoading}'
          : text.randomCallStickyLabel,
      excludeSemantics: true,
      onTap: start,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _setPressed(true) : null,
        onTapUp: enabled ? (_) => _setPressed(false) : null,
        onTapCancel: enabled ? () => _setPressed(false) : null,
        onTap: start,
        child: AnimatedOpacity(
          opacity: enabled || view.busy ? 1 : .5,
          duration: const Duration(milliseconds: 180),
          child: Padding(
            // Widens the tap area a little past the label's ends.
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedScale(
                  scale: _pressed ? .92 : 1,
                  duration: motion,
                  curve: Curves.easeOut,
                  child: AnimatedContainer(
                    duration: motion,
                    width: roundRandomCallDiameter,
                    height: roundRandomCallDiameter,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: Palette.gradient,
                      // The glass ring, and a soft violet glow that dims
                      // while pressed.
                      border: Border.all(color: Glass.border),
                      boxShadow: Glass.glow(
                        alpha: _pressed ? .22 : .4,
                        blur: _pressed ? 12 : 22,
                      ),
                    ),
                    foregroundDecoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Palette.black.withValues(
                        alpha: _pressed ? .12 : 0,
                      ),
                    ),
                    child: view.busy
                        ? const BusySpinner(color: Palette.white)
                        : const Icon(
                            Icons.videocam_rounded,
                            size: 28,
                            color: Palette.white,
                          ),
                  ),
                ),
                const SizedBox(height: roundRandomCallGap),
                // One line, growing with the text size up to 130%.
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: roundRandomCallMaxTextScale,
                  child: Text(
                    view.busy
                        ? text.randomCallStarting
                        : text.randomCallStickyLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: _roundLabelStyle().copyWith(
                      color: AppColors.of(context).textPrimary,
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
}
