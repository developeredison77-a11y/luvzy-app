import 'package:flutter/material.dart';

import '../../../../../core/text/formats.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../domain/entities/chat_message.dart';

/// How far one of the member's own messages got.
enum MessageStatus { sent, delivered, read }

/// The status of [message] given how far the other member has read
/// ([readThroughId]) and received ([deliveredThroughId]) the viewer's
/// messages.
MessageStatus messageStatusOf(
  ChatMessage message, {
  int? readThroughId,
  int? deliveredThroughId,
}) {
  if (message.readAt != null || message.id <= (readThroughId ?? 0)) {
    return MessageStatus.read;
  }
  if (message.deliveredAt != null || message.id <= (deliveredThroughId ?? 0)) {
    return MessageStatus.delivered;
  }
  return MessageStatus.sent;
}

/// A chat bubble with its time and, for the member's own messages, WhatsApp
/// style ticks: one grey tick once sent, two grey ticks once delivered to the
/// other member's device, two blue ticks once read.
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
    final time = jmFormat(l10n.localeName).format(message.createdAt);
    final footerStyle = Styles.quicksand10.copyWith(
      color: mine ? Colors.white70 : colors.textDim,
    );
    return Align(
      alignment: mine
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: _bubble(
          mine: mine,
          child: Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * .77,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              gradient: mine
                  ? const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Palette.purple, Palette.violet],
                    )
                  : Glass.fill,
              border: mine ? null : Border.all(color: Glass.fieldBorder),
              boxShadow: mine && !inPageSkeleton(context)
                  ? Glass.glow(alpha: .35, blur: 16)
                  : null,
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
                  child: message.removed
                      ? Text(
                          l10n.chatMessageRemoved,
                          style: Styles.quicksand14.copyWith(
                            color: mine ? Colors.white70 : colors.textMuted,
                            fontStyle: FontStyle.italic,
                          ),
                        )
                      : Text(
                          message.body,
                          style: Styles.quicksand14.copyWith(
                            color: mine ? Palette.white : colors.textPrimary,
                          ),
                        ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(time, style: footerStyle),
                    if (mine) ...[
                      const SizedBox(width: 4),
                      MessageTicks(status: status, color: Colors.white70),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The member's own bubble is one solid bone while a skeleton draws it.
  static Widget _bubble({required bool mine, required Widget child}) =>
      mine ? SkeletonBone(radius: 17, child: child) : child;
}

/// WhatsApp style ticks: one tick (sent), two ticks (delivered) or two blue
/// ticks (read), spoken as "Sent", "Delivered" or "Read". [color] is the
/// sent/delivered tick colour; read ticks are always blue.
class MessageTicks extends StatelessWidget {
  const MessageTicks({
    required this.status,
    required this.color,
    this.size = 16,
    super.key,
  });

  final MessageStatus status;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return Semantics(
      container: true,
      label: switch (status) {
        MessageStatus.read => l10n.chatTickRead,
        MessageStatus.delivered => l10n.chatTickDelivered,
        MessageStatus.sent => l10n.chatTickSent,
      },
      excludeSemantics: true,
      child: Icon(
        status == MessageStatus.sent
            ? Icons.done_rounded
            : Icons.done_all_rounded,
        key: ValueKey('chat-tick-${status.name}'),
        size: size,
        color: status == MessageStatus.read ? Palette.tickRead : color,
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
        yMMMMdFormat(appText.localeName).format(date),
        style: Styles.quicksand11Medium.copyWith(
          color: AppColors.of(context).textDim,
        ),
      ),
    ),
  );
}
