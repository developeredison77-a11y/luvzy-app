import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/navigation/app_navigator.dart';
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

/// Clears the signed-out notice (for example "Your account is not active.")
/// once the signed-out landing page it wraps is shown. The notice is not
/// shown as a toast: a forced sign-out comes from an admin action
/// (suspension, removed verification, ended sessions) or the server, and
/// admin changes never toast the member. Signing out by the member's own
/// action (account deletion) shows its own toast on that page.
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
    if (state case AuthGateSignedOut(notice: _?)) {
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
