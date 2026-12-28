import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/navigation/app_navigator.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../auth/gate/presentation/bloc/auth_gate_bloc.dart';
import '../../../../auth/gate/presentation/bloc/auth_gate_state.dart';
import '../bloc/member_terms_bloc.dart';
import '../bloc/member_terms_event.dart';
import '../bloc/member_terms_state.dart';

/// Sits above the router: tells [MemberTermsBloc] who is signed in and opens
/// the acceptance page when it asks.
class MemberTermsHost extends StatefulWidget {
  const MemberTermsHost({
    required this.navigator,
    required this.child,
    super.key,
  });

  final AppNavigator navigator;
  final Widget child;

  @override
  State<MemberTermsHost> createState() => _MemberTermsHostState();
}

class _MemberTermsHostState extends State<MemberTermsHost> {
  @override
  void initState() {
    super.initState();
    // The gate may have settled before this was built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _report(context.read<AuthGateBloc>().state);
    });
  }

  void _report(AuthGateState state) => context.read<MemberTermsBloc>().add(
    MemberTermsAccountChanged(
      state is AuthGateActive ? state.account : null,
      signedOut: state is AuthGateSignedOut,
    ),
  );

  void _open() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final matches =
          widget.navigator.router.routerDelegate.currentConfiguration.matches;
      final open = matches.any(
        (match) => match.matchedLocation == AppRoutes.memberTerms,
      );
      if (!open) widget.navigator.push(AppRoutes.memberTerms);
    });
    // Nothing else may be animating: ask for the frame the push waits for.
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) => MultiBlocListener(
    listeners: [
      BlocListener<AuthGateBloc, AuthGateState>(
        listener: (context, state) => _report(state),
      ),
      BlocListener<MemberTermsBloc, MemberTermsState>(
        listenWhen: (previous, current) =>
            current is MemberTermsOpen &&
            (previous is! MemberTermsOpen ||
                previous.request != current.request),
        listener: (context, state) => _open(),
      ),
    ],
    child: widget.child,
  );
}
