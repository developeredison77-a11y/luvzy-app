import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../auth/domain/entities/account.dart';
import '../../../auth/gate/presentation/bloc/auth_gate_bloc.dart';
import '../../../auth/gate/presentation/bloc/auth_gate_state.dart';

/// Whether the signed-in member is a girl. Girls only browse boys and get no
/// Explore entry point; false while the account is unknown or when no auth
/// gate is above [context].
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
