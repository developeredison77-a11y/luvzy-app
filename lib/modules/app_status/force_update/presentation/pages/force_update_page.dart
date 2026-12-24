import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../domain/entities/app_block.dart';
import '../../../gate/presentation/bloc/app_status_bloc.dart';
import '../../../gate/presentation/bloc/app_status_event.dart';
import '../../../gate/presentation/bloc/app_status_state.dart';
import '../../../presentation/widgets/app_block_view.dart';
import '../../../presentation/widgets/logout_action.dart';
import '../../../presentation/widgets/store_failure_listener.dart';

/// Shown when this version is older than the minimum the server accepts.
/// Blocks every other page until the app is updated.
class ForceUpdatePage extends StatelessWidget {
  const ForceUpdatePage({required this.signedIn, super.key});

  /// Whether a member is signed in (shows Log out).
  final bool signedIn;

  @override
  Widget build(BuildContext context) => StoreFailureListener(
    child: BlocBuilder<AppStatusBloc, AppStatusState>(
      builder: (context, state) {
        final block = switch (state) {
          AppStatusBlocked(block: final AppBlockForcedUpdate block) => block,
          _ => const AppBlockForcedUpdate(),
        };
        return AppBlockView(
          icon: Icons.system_update_rounded,
          title: appText.appStatusUpdateRequiredTitle,
          messages: [block.message ?? appText.appStatusUpdateRequiredMessage],
          actions: [
            if (block.storeUrl != null)
              GradientButton(
                label: appText.appStatusUpdateNow,
                icon: Icons.system_update_rounded,
                onPressed: () => context.read<AppStatusBloc>().add(
                  const AppStatusStoreOpenRequested(),
                ),
              ),
            if (signedIn) const LogoutAction(),
          ],
        );
      },
    ),
  );
}
