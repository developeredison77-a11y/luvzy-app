import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/text/text.dart';
import '../../../../core/navigation/app_routes.dart';
import '../../../../shared/widgets/error_note.dart';
import '../../../../shared/widgets/gradient_button.dart';

/// Shown when the server refuses discovery (403) because the member's own
/// profile has no date of birth or city yet.
class CompleteProfileNote extends StatelessWidget {
  const CompleteProfileNote({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StateNote(
          icon: Icons.person_outline,
          title: l10n.discoveryProfileIncompleteTitle,
          message: l10n.discoveryProfileIncompleteMessage,
        ),
        const SizedBox(height: 10),
        AppOutlineButton(
          label: l10n.discoveryProfileIncompleteEdit,
          icon: Icons.edit_outlined,
          onPressed: () => context.push(AppRoutes.editProfile),
        ),
      ],
    );
  }
}
