import 'package:flutter/widgets.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../bloc/explore_state.dart';

/// Confirms a heart tap on a member card once the server accepted it. A
/// girl card is liked by a boy; a boy card gets an interest from a girl.
void showInterestChangedToast(BuildContext context, ExploreInterestChanged s) {
  final l10n = appText;
  final name = s.member.name;
  AppToast.success(
    context,
    s.member.isGirl
        ? (s.interested
              ? l10n.discoveryToastLiked(name)
              : l10n.discoveryToastUnliked)
        : (s.interested
              ? l10n.discoveryToastInterestSent(name)
              : l10n.discoveryToastInterestWithdrawn),
  );
}
