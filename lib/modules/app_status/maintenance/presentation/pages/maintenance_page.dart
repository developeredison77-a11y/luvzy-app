import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/text/text.dart';
import '../../../domain/entities/app_block.dart';
import '../../../gate/presentation/bloc/app_status_bloc.dart';
import '../../../gate/presentation/bloc/app_status_state.dart';
import '../../../presentation/widgets/app_block_view.dart';
import '../../../presentation/widgets/logout_action.dart';

/// Shown while the service is down for maintenance. Blocks every other
/// page; leaves by itself when the status turns off.
class MaintenancePage extends StatelessWidget {
  const MaintenancePage({required this.signedIn, super.key});

  /// Whether a member is signed in (shows Log out).
  final bool signedIn;

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<AppStatusBloc, AppStatusState>(
        builder: (context, state) {
          final block = switch (state) {
            AppStatusBlocked(block: final AppBlockMaintenance block) => block,
            _ => const AppBlockMaintenance(),
          };
          return AppBlockView(
            icon: Icons.build_rounded,
            title: block.title ?? appText.appStatusMaintenanceTitle,
            messages: [
              block.description ?? appText.appStatusMaintenanceMessage,
              ?block.restoreMessage,
            ],
            actions: [if (signedIn) const LogoutAction()],
          );
        },
      );
}
