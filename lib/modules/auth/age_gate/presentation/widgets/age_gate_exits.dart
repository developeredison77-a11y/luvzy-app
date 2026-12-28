import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../gate/presentation/bloc/auth_gate_bloc.dart';
import '../../../gate/presentation/bloc/auth_gate_state.dart';
import '../bloc/age_gate_bloc.dart';
import '../bloc/age_gate_event.dart';
import '../bloc/age_gate_state.dart';

/// The ways out of the 18+ screens: the wallet (a host: her earnings and
/// withdrawals; she has no wallet), contact support, delete the account and
/// sign out. Needs an [AgeGateBloc] and the [AuthGateBloc] above it.
class AgeGateExits extends StatelessWidget {
  const AgeGateExits({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final state = context.watch<AgeGateBloc>().state;
    final signingOut = state is AgeGateSigningOut;
    final isHost = context.select<AuthGateBloc, bool>(
      (gate) => gate.state.account?.isGirl ?? false,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppOutlineButton(
          label: isHost ? l10n.commonNavEarnings : l10n.walletScreenTitle,
          icon: Icons.account_balance_wallet_outlined,
          onPressed: () =>
              context.push(isHost ? AppRoutes.earnings : AppRoutes.wallet),
        ),
        const SizedBox(height: 10),
        AppOutlineButton(
          label: l10n.authPendingSupportTitle,
          icon: Icons.support_agent_rounded,
          onPressed: () => context.push(AppRoutes.supportRequests),
        ),
        const SizedBox(height: 10),
        AppOutlineButton(
          label: l10n.authPendingDeleteTitle,
          icon: Icons.person_remove_outlined,
          onPressed: () => context.push(AppRoutes.deleteAccount),
        ),
        const SizedBox(height: 10),
        AppOutlineButton(
          label: signingOut ? l10n.authSigningOut : l10n.authSignOutButton,
          icon: Icons.logout_rounded,
          onPressed: signingOut
              ? null
              : () => context.read<AgeGateBloc>().add(
                  const AgeGateSignOutRequested(),
                ),
        ),
      ],
    );
  }
}
