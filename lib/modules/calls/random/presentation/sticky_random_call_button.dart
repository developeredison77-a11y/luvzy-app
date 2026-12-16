import 'package:flutter/material.dart';

import '../../../../core/text/text.dart';
import '../../../../shared/style/palette.dart';
import '../../../../shared/widgets/busy_spinner.dart';
import '../../../../shared/widgets/skeletons.dart';
import 'random_call_action.dart';

/// The glossy sphere's size and the size of the glowing ring around it (the
/// whole button).
const double roundRandomCallDiameter = 62;
const double roundRandomCallRingDiameter = 76;

/// Height of the round button (its ring). Kept as a function so callers do
/// not depend on how the button is drawn.
double roundRandomCallHeight(BuildContext context) =>
    roundRandomCallRingDiameter;

/// The round Random Call button raised in the middle of a boy's bottom
/// navigation: a glossy violet-to-magenta sphere with the video icon inside a
/// dark, glowing ring. No visible label (screen readers hear "Start Random
/// Call"). Shows only for a member who may start random calls and while
/// [visible] (the shell hides it while the keyboard is open); fades and
/// slides in and out.
///
/// With [placeholder], a bone circle of the same size stands in while the
/// button is [visible] but the member is not known to be eligible yet (the
/// profile is still loading). The real button replaces it in place with a
/// short fade, without the slide.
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

/// A bone circle of the button's full size, so nothing moves when the real
/// button arrives. Not focusable, not tappable.
class _RoundRandomCallPlaceholder extends StatelessWidget {
  const _RoundRandomCallPlaceholder({super.key});

  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
    child: IgnorePointer(
      child: SkeletonShimmer(
        color: Skeletons.raisedBone,
        child: SkeletonCircle(size: roundRandomCallRingDiameter),
      ),
    ),
  );
}

/// The round button: the dark ring with its violet glow and lit rim, and the
/// glossy sphere with the video icon. The whole ring is the tap target; a
/// press shrinks and darkens the sphere slightly. While a call is being
/// placed the sphere shows a spinner and taps are ignored.
class _RoundRandomCall extends StatefulWidget {
  const _RoundRandomCall({required this.view, super.key});

  final RandomCallView view;

  @override
  State<_RoundRandomCall> createState() => _RoundRandomCallState();
}

class _RoundRandomCallState extends State<_RoundRandomCall> {
  bool _pressed = false;

  /// The sphere: blue-violet at the top left into magenta at the bottom right.
  static const _sphere = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF6D5BFF), Palette.violet, Color(0xFFE94BD8)],
    stops: [0, .5, 1],
  );

  /// The glass shine on the sphere's upper left.
  static const _shine = RadialGradient(
    center: Alignment(-.45, -.6),
    radius: .75,
    colors: [Color(0x66FFFFFF), Color(0x00FFFFFF)],
  );

  /// The same while pressed: a faint shine over a slight shade.
  static const _shinePressed = RadialGradient(
    center: Alignment(-.45, -.6),
    radius: 1.2,
    colors: [Color(0x26FFFFFF), Color(0x1F000000)],
  );

  /// The lit rim of the ring: lavender at the top fading to violet and pink.
  static const _rim = SweepGradient(
    colors: [
      Color(0xFFE9D5FF),
      Palette.violet,
      Palette.pink,
      Palette.purple,
      Color(0xFFE9D5FF),
    ],
    stops: [0, .3, .55, .8, 1],
    transform: GradientRotation(-1.9),
  );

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
          // The ring: a thin lit rim around a dark well, glowing violet.
          child: Container(
            width: roundRandomCallRingDiameter,
            height: roundRandomCallRingDiameter,
            padding: const EdgeInsets.all(1.6),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: _rim,
              boxShadow: [
                BoxShadow(
                  color: Palette.violet.withValues(alpha: _pressed ? .3 : .55),
                  blurRadius: _pressed ? 14 : 26,
                  spreadRadius: -2,
                ),
              ],
            ),
            child: DecoratedBox(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFF120A2C),
              ),
              child: Center(
                child: AnimatedScale(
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
                      gradient: _sphere,
                      border: Border.all(
                        color: Palette.white.withValues(alpha: .28),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Palette.pink.withValues(alpha: .35),
                          blurRadius: 16,
                          spreadRadius: -4,
                          offset: const Offset(2, 4),
                        ),
                      ],
                    ),
                    // The shine; a press dims it (with the smaller glow and
                    // scale, that reads as pushed in).
                    foregroundDecoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: _pressed ? _shinePressed : _shine,
                    ),
                    child: view.busy
                        ? const BusySpinner(color: Palette.white)
                        : const Icon(
                            Icons.videocam_rounded,
                            size: 30,
                            color: Palette.white,
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
