import '../../../domain/entities/support_request.dart';

/// Layout-only content for the support loading skeletons: the pages draw their
/// real widgets with these requests and messages and a `PageSkeleton` paints
/// them as bones. Nothing here is ever shown as content; it gives text the
/// length real text has (subjects, references, message bodies).
abstract final class SupportPlaceholders {
  /// [count] requests: the first two open (one with an unread reply), then
  /// resolved ones.
  static List<SupportRequestSummary> requests(int count) => [
    for (var i = 0; i < count; i++)
      SupportRequestSummary(
        reference: 'SR-${1042 - i}',
        subject: 'My withdrawal has not arrived',
        topic: SupportTopic.earnings,
        status: i < 2 ? SupportStatus.open : SupportStatus.resolved,
        replied: i.isEven,
        unreadCount: i == 0 ? 1 : 0,
        lastMessage:
            'Thanks for writing to us. We checked your payout and it will '
            'reach your bank account within two working days.',
        lastMessageAt: DateTime(2026, 12, 16 - i, 10, 30),
        createdAt: DateTime(2026, 12, 14 - i, 9, 15),
      ),
  ];

  /// An open conversation: the team, the member, the team.
  static final thread = SupportThread(
    reference: 'SR-1042',
    subject: 'My withdrawal has not arrived',
    topic: SupportTopic.earnings,
    status: SupportStatus.open,
    createdAt: DateTime(2026, 12, 14, 9, 15),
    messages: [
      SupportMessage(
        id: -1,
        mine: false,
        sender: 'LUVZY Support',
        body:
            'Hello, thanks for contacting us. Could you tell us the date of '
            'your withdrawal request?',
        createdAt: DateTime(2026, 12, 14, 9, 40),
      ),
      SupportMessage(
        id: -2,
        mine: true,
        sender: 'You',
        body: 'I asked for it on 10 December.',
        createdAt: DateTime(2026, 12, 14, 10, 5),
      ),
      SupportMessage(
        id: -3,
        mine: false,
        sender: 'LUVZY Support',
        body:
            'Thank you. We checked your payout and it will reach your bank '
            'account within two working days.',
        createdAt: DateTime(2026, 12, 14, 11, 20),
      ),
    ],
  );
}
