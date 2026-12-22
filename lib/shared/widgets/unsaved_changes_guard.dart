import 'package:flutter/material.dart';

import '../../core/text/text.dart';
import 'confirm_dialog.dart';

/// Asks before Back (system or an in-page button that calls
/// `Navigator.maybePop`) throws away what the member typed. While [dirty] is
/// false Back works as usual. [onDiscard] leaves the page once the member
/// confirms.
class UnsavedChangesGuard extends StatelessWidget {
  const UnsavedChangesGuard({
    required this.dirty,
    required this.onDiscard,
    required this.child,
    super.key,
  });

  final bool dirty;
  final VoidCallback onDiscard;
  final Widget child;

  Future<void> _ask(BuildContext context) async {
    final discard = await showConfirmDialog(
      context,
      title: appText.commonDiscardTitle,
      message: appText.commonDiscardMessage,
      confirm: appText.commonDiscardConfirm,
    );
    if (discard == true && context.mounted) onDiscard();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !dirty,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop && dirty) _ask(context);
    },
    child: child,
  );
}
