import 'package:flutter/widgets.dart';

import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../../calls/random/presentation/random_call_action.dart';

void _inert() {}

/// The shared [RandomCallAction] of Home's welcome, hero and random card,
/// except while a page skeleton draws it: then the buttons are drawn for the
/// member's role from [readRole] without reading the call state, so the
/// skeleton needs no call Bloc and never shows a busy button.
class HomeRandomCall extends StatelessWidget {
  const HomeRandomCall({
    required this.readRole,
    required this.builder,
    super.key,
  });

  final String? Function() readRole;
  final Widget Function(BuildContext context, RandomCallView view) builder;

  @override
  Widget build(BuildContext context) {
    if (!inPageSkeleton(context)) {
      return RandomCallAction(readRole: readRole, builder: builder);
    }
    return builder(
      context,
      RandomCallView(eligible: readRole() == 'boy', busy: false, start: _inert),
    );
  }
}
