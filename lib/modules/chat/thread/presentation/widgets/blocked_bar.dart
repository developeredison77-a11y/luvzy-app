import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';

/// Shown instead of the composer while messages are blocked. Only the
/// member who blocked can undo it, so [onUnblock] is null when the other
/// member blocked.
class BlockedBar extends StatelessWidget {
  const BlockedBar({
    required this.name,
    required this.blockedByMe,
    required this.unblocking,
    required this.onUnblock,
    super.key,
  });

  final String name;
  final bool blockedByMe;
  final bool unblocking;
  final VoidCallback? onUnblock;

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
            Icon(Icons.block_rounded, color: colors.textMuted, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  blockedByMe
                      ? l10n.chatBlockedByMe(name)
                      : l10n.chatBlockedByThem,
                  style: Styles.quicksand13,
                ),
              ),
            ),
            if (blockedByMe && onUnblock != null)
              TextButton(
                onPressed: unblocking ? null : onUnblock,
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                child: Text(
                  unblocking
                      ? l10n.chatBlockedUnblocking
                      : l10n.chatBlockedUnblock,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
