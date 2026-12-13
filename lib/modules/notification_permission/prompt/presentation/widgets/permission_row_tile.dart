import 'package:flutter/material.dart';

import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/gradient_button.dart';

/// One permission that is still off: icon, what it gives the member, and
/// the button that turns it on (or opens the phone settings).
class PermissionRowTile extends StatelessWidget {
  const PermissionRowTile({
    required this.icon,
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.onPressed,
    this.busy = false,
    this.actionKey,
    super.key,
  });

  final IconData icon;
  final String title;
  final String body;
  final String actionLabel;

  /// Null disables the button.
  final VoidCallback? onPressed;
  final bool busy;
  final Key? actionKey;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: Glass.iconGradient,
              ),
              child: Icon(icon, size: 20, color: Palette.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Styles.quicksand14Bold),
                  const SizedBox(height: 2),
                  Text(
                    body,
                    style: Styles.quicksand12.copyWith(color: colors.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            GradientButton(
              key: actionKey,
              label: actionLabel,
              compact: true,
              busy: busy,
              onPressed: onPressed,
            ),
          ],
        ),
      ),
    );
  }
}
