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

/// Shown when LUVZY moved to another Play Store listing. Mandatory: no other
/// page opens; the button opens the new app's store page.
class MigrationPage extends StatelessWidget {
  const MigrationPage({required this.signedIn, super.key});

  /// Whether a member is signed in (shows Log out).
  final bool signedIn;

  @override
  Widget build(BuildContext context) => StoreFailureListener(
    child: BlocBuilder<AppStatusBloc, AppStatusState>(
      builder: (context, state) {
        final block = switch (state) {
          AppStatusBlocked(block: final AppBlockMigration block) => block,
          _ => const AppBlockMigration(),
        };
        final name = block.appName;
        return AppBlockView(
          icon: Icons.swap_horiz_rounded,
          title: block.title ?? appText.appStatusMigrationTitle,
          messages: [
            block.description ??
                (name == null
                    ? appText.appStatusMigrationMessageGeneric
                    : appText.appStatusMigrationMessage(name)),
            if (name != null) appText.appStatusMigrationNewApp(name),
          ],
          actions: [
            if (block.storeUrl != null)
              GradientButton(
                label: appText.appStatusInstallNewApp,
                icon: Icons.download_rounded,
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
