import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/navigation/app_navigator.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../injection_container.dart';
import '../bloc/permissions_prompt_trigger_bloc.dart';
import '../bloc/permissions_prompt_trigger_event.dart';
import '../bloc/permissions_prompt_trigger_state.dart';

/// Wraps the app (module `wrapApp`). Each time a signed-in member lands on
/// Home after a login or registration it opens the permissions page on top
/// when something is off. Registration, setup and every gated page come
/// before Home, so they are never interrupted, and the page can always be
/// closed.
class PermissionsPromptHost extends StatefulWidget {
  const PermissionsPromptHost({
    required this.navigator,
    required this.child,
    super.key,
  });

  final AppNavigator navigator;
  final Widget child;

  @override
  State<PermissionsPromptHost> createState() => _PermissionsPromptHostState();
}

class _PermissionsPromptHostState extends State<PermissionsPromptHost> {
  late final PermissionsPromptTriggerBloc _trigger =
      sl<PermissionsPromptTriggerBloc>();

  @override
  void initState() {
    super.initState();
    widget.navigator.router.routerDelegate.addListener(_onRoute);
  }

  @override
  void dispose() {
    widget.navigator.router.routerDelegate.removeListener(_onRoute);
    _trigger.close();
    super.dispose();
  }

  void _onRoute() {
    final path =
        widget.navigator.router.routerDelegate.currentConfiguration.uri.path;
    if (path == AppRoutes.home) {
      _trigger.add(const PermissionsPromptHomeReached());
    }
  }

  @override
  Widget build(BuildContext context) =>
      BlocListener<PermissionsPromptTriggerBloc, PermissionsPromptTriggerState>(
        bloc: _trigger,
        listenWhen: (previous, current) =>
            current is PermissionsPromptTriggerDue,
        listener: (context, state) =>
            widget.navigator.push(AppRoutes.permissionsPrompt),
        child: widget.child,
      );
}
