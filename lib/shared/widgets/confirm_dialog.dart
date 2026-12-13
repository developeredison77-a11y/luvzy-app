import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/text/text.dart';
import '../style/app_colors.dart';

/// Asks to confirm an action. True when confirmed, false or null otherwise.
Future<bool?> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String? confirm,
}) => showDialog<bool>(
  context: context,
  // One blur over the page behind the dialog; the dialog itself is glass.
  builder: (context) => BackdropFilter(
    filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
    child: AlertDialog(
      title: Text(title),
      content: Text(
        message,
        style: TextStyle(color: AppColors.of(context).textMuted),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(appText.commonActionCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirm ?? appText.commonContinue),
        ),
      ],
    ),
  ),
);
