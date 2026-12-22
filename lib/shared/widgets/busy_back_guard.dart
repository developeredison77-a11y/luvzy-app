import 'package:flutter/material.dart';

import '../../core/text/text.dart';
import 'app_toast.dart';

/// Blocks the system Back button while [busy] (a payment, a purchase, an
/// upload) and says why with a toast. Page buttons that pop directly are not
/// affected.
class BusyBackGuard extends StatelessWidget {
  const BusyBackGuard({required this.busy, required this.child, super.key});

  final bool busy;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop && busy) AppToast.info(context, appText.commonBackBusy);
    },
    child: child,
  );
}
