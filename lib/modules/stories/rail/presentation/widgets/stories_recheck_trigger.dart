import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../shared/widgets/tab_reselect_scope.dart';
import '../bloc/stories_rail_bloc.dart';
import '../bloc/stories_rail_event.dart';

/// Asks the stories rail to look again whether stories are on when the app
/// comes back to the foreground and when the member taps Home while on Home.
/// The rail itself ignores a request made less than 30 seconds after its
/// last check. Draws nothing of its own. Needs a [StoriesRailBloc] above it.
class StoriesRecheckTrigger extends StatefulWidget {
  const StoriesRecheckTrigger({required this.child, super.key});

  final Widget child;

  @override
  State<StoriesRecheckTrigger> createState() => _StoriesRecheckTriggerState();
}

class _StoriesRecheckTriggerState extends State<StoriesRecheckTrigger> {
  late final AppLifecycleListener _lifecycle;
  ValueNotifier<int>? _reselects;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _recheck);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final notifier = TabReselectScope.maybeOf(context);
    if (!identical(notifier, _reselects)) {
      _reselects?.removeListener(_recheck);
      _reselects = notifier?..addListener(_recheck);
    }
  }

  void _recheck() {
    if (!mounted) return;
    context.read<StoriesRailBloc>().add(const StoriesRailRecheckRequested());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _reselects?.removeListener(_recheck);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
