import 'package:flutter/material.dart';

import '../../../core/text/text.dart';

/// Makes a member's avatar or name tappable: a button of at least 44 x 44.
/// Pass a null [onTap] for a member who must not open (the signed-in
/// member); [child] then shows as it is.
///
/// The button reads "Open {name}'s profile", plus [detail] when given (for
/// example the comment time). With [excludeFromSemantics] it is a silent tap
/// target, so a neighbouring [StoryProfileTap] is the only focus stop.
class StoryProfileTap extends StatelessWidget {
  const StoryProfileTap({
    required this.name,
    required this.onTap,
    required this.child,
    this.detail,
    this.excludeFromSemantics = false,
    super.key,
  });

  final String name;
  final VoidCallback? onTap;
  final Widget child;
  final String? detail;
  final bool excludeFromSemantics;

  @override
  Widget build(BuildContext context) {
    if (onTap == null) return child;
    final target = InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          widthFactor: 1,
          child: child,
        ),
      ),
    );
    if (excludeFromSemantics) return ExcludeSemantics(child: target);
    final label = appText.storiesOpenProfile(name);
    return Semantics(
      button: true,
      label: detail == null ? label : '$label, $detail',
      excludeSemantics: true,
      child: target,
    );
  }
}
