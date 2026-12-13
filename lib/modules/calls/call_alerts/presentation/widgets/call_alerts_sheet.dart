import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';

/// Explains why LUVZY asks for notifications before the system prompt.
/// True when the member chose to continue.
Future<bool?> showCallAlertsSheet(BuildContext context) =>
    showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Glass.sheetFill,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(Glass.sheetRadius),
        ),
        side: BorderSide(color: Glass.border),
      ),
      builder: (context) => const CallAlertsSheet(),
    );

class CallAlertsSheet extends StatelessWidget {
  const CallAlertsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 26),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Eyebrow(l10n.callsAlertsExplainEyebrow),
            const SizedBox(height: 7),
            Text(
              l10n.callsAlertsExplainTitle,
              style: Styles.quicksandDynamic(size: 23, weight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Text(
              l10n.callsAlertsExplainMessage,
              style: Styles.quicksand14.copyWith(color: colors.textMuted),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: GradientButton(
                key: const ValueKey('call-alerts-continue'),
                label: l10n.callsAlertsExplainContinue,
                icon: Icons.notifications_active_rounded,
                onPressed: () => Navigator.of(context).pop(true),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: TextButton(
                key: const ValueKey('call-alerts-later'),
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(
                  l10n.callsAlertsExplainLater,
                  style: Styles.quicksand14.copyWith(color: colors.textMuted),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
