import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../auth/gate/presentation/bloc/auth_gate_bloc.dart';
import '../../../../auth/gate/presentation/bloc/auth_gate_event.dart';
import '../../../../auth/gate/presentation/bloc/auth_gate_state.dart';
import '../bloc/app_status_bloc.dart';
import '../bloc/app_status_state.dart';

/// Recovers the session after a block ends. A cold start under maintenance
/// (or an outdated app) reaches the server only to be refused, so the auth
/// gate keeps the stored token without an account and never started the
/// session (realtime, incoming calls). When the block lifts, the gate
/// re-reads the account, which runs the normal session start. Sits above
/// the router (`AppModule.wrapApp`).
class SessionRecoveryListener extends StatelessWidget {
  const SessionRecoveryListener({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      BlocListener<AppStatusBloc, AppStatusState>(
        listenWhen: (previous, current) =>
            previous is AppStatusBlocked && current is! AppStatusBlocked,
        listener: (context, state) {
          final gate = context.read<AuthGateBloc>();
          if (gate.state case AuthGateActive(account: null)) {
            gate.add(const AuthGateRefreshRequested());
          }
        },
        child: child,
      );
}
