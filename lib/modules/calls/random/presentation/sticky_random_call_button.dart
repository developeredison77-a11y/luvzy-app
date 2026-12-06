import 'package:flutter/material.dart';

import '../../../../core/text/text.dart';
import '../../../../shared/style/palette.dart';
import '../../../../shared/widgets/gradient_button.dart';
import 'random_call_action.dart';

/// Height reserved below the page content so the last items stay reachable
/// when the sticky button floats over them (pill plus its margins).
const double stickyRandomCallExtent = 68;

/// The floating "Start random call" pill. Shows only for a member who may
/// start random calls and while [visible] (the shell hides it on the Calls
/// tab, forms and while the keyboard is open); fades and slides in and out.
class StickyRandomCallButton extends StatelessWidget {
  const StickyRandomCallButton({
    required this.visible,
    required this.readRole,
    super.key,
  });

  final bool visible;

  /// See [RandomCallAction.readRole].
  final String? Function() readRole;

  @override
  Widget build(BuildContext context) => RandomCallAction(
    readRole: readRole,
    builder: (context, view) => AnimatedSwitcher(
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
      child: visible && view.eligible
          ? DecoratedBox(
              key: const ValueKey('sticky-random-call'),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(30),
                boxShadow: [
                  BoxShadow(
                    color: Palette.violet.withValues(alpha: .35),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: GradientButton(
                compact: true,
                icon: Icons.videocam,
                label: appText.randomCallStart,
                busy: view.busy,
                busyLabel: appText.randomCallStarting,
                onPressed: view.start,
              ),
            )
          : const SizedBox.shrink(key: ValueKey('sticky-random-call-none')),
    ),
  );
}
