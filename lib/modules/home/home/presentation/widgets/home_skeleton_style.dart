import 'package:flutter/material.dart';

import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../../../shared/widgets/skeletons.dart';

/// The look of every Home placeholder: a light grey-violet bone with a soft
/// 10% sweep, so the page skeleton and each section's own loading view match.
abstract final class HomeSkeletonStyle {
  static const bone = Skeletons.raisedBone;

  /// The page placeholder: [child] (the page's real layout, filled with
  /// placeholder data) drawn as bones, announced once as "Loading…".
  static Widget page(Widget child) =>
      PageSkeleton(boneColor: bone, child: child);

  /// A part of a section that is still loading, drawn as bones: [child] is
  /// the part's real widget built from placeholder data. Inside the page
  /// skeleton it is [child] itself (the page skeleton already draws it).
  static Widget part(BuildContext context, Widget child, {String? label}) =>
      inPageSkeleton(context)
      ? child
      : PageSkeleton(boneColor: bone, label: label, child: child);
}
