import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../domain/entities/support_request.dart';
import '../../../requests/presentation/widgets/support_labels.dart';

/// One message: the member's on the right, the team's on the left with the
/// server's sender name.
class SupportMessageBubble extends StatelessWidget {
  const SupportMessageBubble({required this.message, super.key});

  final SupportMessage message;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final mine = message.mine;
    final time = supportTime(l10n, message.createdAt);
    return Align(
      alignment: mine
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * .78,
        ),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          decoration: mine
              ? BoxDecoration(
                  gradient: Palette.gradient,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: Glass.glow(alpha: .35, blur: 16),
                )
              : Glass.decoration(radius: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                mine ? l10n.supportSenderYou : message.sender,
                style: Styles.quicksand11Bold.copyWith(
                  color: mine ? Palette.white : Palette.eyebrow,
                ),
              ),
              const SizedBox(height: 3),
              SelectableText(
                message.body,
                style: Styles.quicksand14.copyWith(
                  color: mine ? Palette.white : colors.textPrimary,
                ),
              ),
              if (time.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  time,
                  style: Styles.quicksand10.copyWith(
                    color: mine
                        ? Palette.white.withValues(alpha: .8)
                        : colors.textDim,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
