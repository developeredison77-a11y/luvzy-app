import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/account.dart';
import 'auth_gate_bloc.dart';
import 'auth_gate_state.dart';

/// Whether the signed-in member is a girl (a host). Pages use it to choose
/// the role's layout, and loading skeletons to draw the role's real cards;
/// false while the account is unknown or when no auth gate is above [context].
bool isGirlMember(BuildContext context) {
  try {
    final account = context
        .select<AuthGateBloc, AuthGateState>((bloc) => bloc.state)
        .account;
    return account?.role == Account.roleGirl;
  } on Object {
    return false;
  }
}
