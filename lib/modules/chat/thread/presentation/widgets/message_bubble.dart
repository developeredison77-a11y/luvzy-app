import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../domain/entities/chat_message.dart';

/// How far one of the member's own messages got.
enum MessageStatus { sent, delivered, read }

/// A chat bubble with its time and, for the member's own messages, the
/// delivery status.
class MessageBubble extends StatelessWidget {
  const MessageBubble({required this.message, required this.status, super.key});

  final ChatMessage message;

  /// Only used for the member's own messages.
  final MessageStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final mine = message.mine;
    final time = DateFormat.jm(l10n.localeName).format(message.createdAt);
    final footer = mine
        ? l10n.chatThreadTimeStatus(switch (status) {
            MessageStatus.read => l10n.chatTickRead,
            MessageStatus.delivered => l10n.chatTickDelivered,
            MessageStatus.sent => l10n.chatTickSent,
          }, time)
        : time;
    return Align(
      alignment: mine
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * .77,
        ),
        margin: const EdgeInsets.only(bottom: 9),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: mine
              ? Palette.purple.withValues(alpha: .85)
              : colors.surfaceRaised,
          borderRadius: BorderRadiusDirectional.only(
            topStart: const Radius.circular(17),
            topEnd: const Radius.circular(17),
            bottomStart: Radius.circular(mine ? 17 : 4),
            bottomEnd: Radius.circular(mine ? 4 : 17),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                message.body,
                style: Styles.quicksand14.copyWith(
                  color: mine ? Palette.white : colors.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              footer,
              style: Styles.quicksand10.copyWith(
                color: mine ? Colors.white70 : colors.textDim,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The date above the first message of a day.
class DayDivider extends StatelessWidget {
  const DayDivider({required this.date, super.key});

  final DateTime date;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Center(
      child: Text(
        DateFormat.yMMMMd(appText.localeName).format(date),
        style: Styles.quicksand11Medium.copyWith(
          color: AppColors.of(context).textDim,
        ),
      ),
    ),
  );
}
