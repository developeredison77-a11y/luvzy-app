import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../gate/presentation/bloc/auth_gate_bloc.dart';
import '../../../gate/presentation/bloc/auth_gate_event.dart';
import '../../../gate/presentation/bloc/auth_gate_state.dart';
import '../bloc/age_gate_bloc.dart';
import '../bloc/age_gate_state.dart';
import '../widgets/age_gate_exits.dart';

/// The under-18 lock: only the [AgeGateExits]. Pulling down reads the account
/// again (the team may have corrected the date).
class AgeRestrictedPage extends StatelessWidget {
  const AgeRestrictedPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final isHost = context.select<AuthGateBloc, bool>(
      (gate) => gate.state.account?.isGirl ?? false,
    );
    return Scaffold(
      body: SafeArea(
        child: BlocListener<AgeGateBloc, AgeGateState>(
          listener: (context, state) {
            if (state is AgeGateSignOutRefused) {
              AppToast.error(context, l10n.signOutInCallToast);
            }
          },
          child: PageScroll(
            onRefresh: () async => context.read<AuthGateBloc>().add(
              const AuthGateRefreshRequested(),
            ),
            children: [
              PageHeading(
                eyebrow: l10n.authLockedEyebrow,
                title: l10n.ageGateRestrictedTitle,
                subtitle: l10n.ageGateRestrictedMessage,
              ),
              if (isHost) ...[
                Text(
                  l10n.ageGateRestrictedHostNote,
                  style: TextStyle(color: AppColors.of(context).textMuted),
                ),
                const SizedBox(height: 20),
              ],
              const AgeGateExits(),
            ],
          ),
        ),
      ),
    );
  }
}
