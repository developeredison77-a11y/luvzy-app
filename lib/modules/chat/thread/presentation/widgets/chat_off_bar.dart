import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';

/// Shown instead of the composer while the host has chat turned off. Past
/// messages stay readable. Only the host can turn chat back on, so
/// [onOpenSettings] is used only when [byMe].
class ChatOffBar extends StatelessWidget {
  const ChatOffBar({
    required this.byMe,
    required this.onOpenSettings,
    super.key,
  });

  final bool byMe;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    return Semantics(
      liveRegion: true,
      child: AppCard(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 8, 8),
        child: Row(
          children: [
            Icon(Icons.chat_bubble_outline, color: colors.textMuted, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  byMe ? l10n.chatOffByMe : l10n.chatOffByThem,
                  style: Styles.quicksand13,
                ),
              ),
            ),
            if (byMe && onOpenSettings != null)
              TextButton(
                onPressed: onOpenSettings,
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                child: Text(l10n.chatOffOpenSettings),
              ),
          ],
        ),
      ),
    );
  }
}
