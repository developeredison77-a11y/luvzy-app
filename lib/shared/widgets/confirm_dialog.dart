import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/text/text.dart';
import '../style/app_colors.dart';
import '../style/text_styles.dart';
import 'gradient_button.dart';

/// Asks to confirm an action. True when confirmed, false or null otherwise.
/// [confirmIcon] leads the action's label (for example a lock for payment).
Future<bool?> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String? confirm,
  IconData? confirmIcon,
}) => showDialog<bool>(
  context: context,
  // One blur over the page behind the dialog; the dialog itself is glass.
  builder: (context) => BackdropFilter(
    filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
    child: AlertDialog(
      scrollable: true,
      title: Text(title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            message,
            style: TextStyle(color: AppColors.of(context).textMuted),
          ),
          const SizedBox(height: 24),
          ConfirmDialogActions(
            cancel: appText.commonActionCancel,
            confirm: confirm ?? appText.commonContinue,
            confirmIcon: confirmIcon,
            onCancel: () => Navigator.pop(context, false),
            onConfirm: () => Navigator.pop(context, true),
          ),
        ],
      ),
    ),
  ),
);

/// The dialog's buttons, stacked: the action as a full-width brand-gradient
/// pill with a glow, and Cancel below it as quiet, borderless muted text.
class ConfirmDialogActions extends StatelessWidget {
  const ConfirmDialogActions({
    super.key,
    required this.cancel,
    required this.confirm,
    required this.onCancel,
    required this.onConfirm,
    this.confirmIcon,
  });

  final String cancel;
  final String confirm;
  final IconData? confirmIcon;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GradientButton(label: confirm, icon: confirmIcon, onPressed: onConfirm),
      const SizedBox(height: 6),
      TextButton(
        onPressed: onCancel,
        style: TextButton.styleFrom(
          foregroundColor: AppColors.of(context).textMuted,
          textStyle: Styles.quicksand14SemiBold,
          minimumSize: const Size.fromHeight(44),
        ),
        child: Text(cancel, textAlign: TextAlign.center),
      ),
    ],
  );
}
