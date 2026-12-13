import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/widgets/skeletons.dart';

/// The look of every Home placeholder, so the page skeleton and each
/// section's own loading view match: a light grey-violet bone with a soft
/// 10% sweep.
abstract final class HomeSkeletonStyle {
  static const bone = Skeletons.raisedBone;

  /// One shared sweep over [child] with the Home bone color. Inside another
  /// group it is transparent.
  static Widget group(Widget child) =>
      SkeletonShimmer(color: bone, child: child);

  /// The whole page placeholder: announced once as "Loading…", not
  /// focusable, not tappable, one sweep.
  static Widget page(Widget child) => Semantics(
    label: appText.commonLoading,
    child: ExcludeSemantics(child: IgnorePointer(child: group(child))),
  );
}
