import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/navigation/app_navigator.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../bloc/auth_gate_bloc.dart';
import '../bloc/auth_gate_event.dart';
import '../bloc/auth_gate_state.dart';

/// Re-runs the router's redirects whenever the gate changes. Sits above the
/// router (`AppModule.wrapApp`).
class AuthGateListener extends StatelessWidget {
  const AuthGateListener({
    required this.navigator,
    required this.child,
    super.key,
  });

  final AppNavigator navigator;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      BlocListener<AuthGateBloc, AuthGateState>(
        listener: (context, state) => navigator.refresh(),
        child: child,
      );
}

/// Shows the signed-out notice (for example "Your account is not active.")
/// once, as a toast over the page it wraps. Used by the signed-out landing
/// page, which the gate always opens after a session ends; it must sit
/// under the navigator so the toast has an overlay.
class SessionNoticeListener extends StatefulWidget {
  const SessionNoticeListener({required this.child, super.key});

  final Widget child;

  @override
  State<SessionNoticeListener> createState() => _SessionNoticeListenerState();
}

class _SessionNoticeListenerState extends State<SessionNoticeListener> {
  @override
  void initState() {
    super.initState();
    // The notice usually arrives before this page is built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _show(context.read<AuthGateBloc>().state);
    });
  }

  void _show(AuthGateState state) {
    if (state case AuthGateSignedOut(:final notice?)) {
      AppToast.info(context, notice);
      context.read<AuthGateBloc>().add(const AuthGateNoticeShown());
    }
  }

  @override
  Widget build(BuildContext context) =>
      BlocListener<AuthGateBloc, AuthGateState>(
        listenWhen: (previous, current) =>
            current is AuthGateSignedOut && current.notice != null,
        listener: (context, state) => _show(state),
        child: widget.child,
      );
}
