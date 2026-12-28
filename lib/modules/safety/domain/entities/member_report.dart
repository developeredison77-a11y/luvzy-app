import 'package:equatable/equatable.dart';

import 'blocked_member.dart';

/// The categories `POST /safety/reports` accepts (backend
/// `StoreUserReportRequest::CATEGORIES`, website `SafetyReportCategory`).
enum ReportCategory {
  spam('spam'),
  harassment('harassment'),
  impersonation('impersonation'),
  inappropriateContent('inappropriate_content'),
  offlineMeetingSolicitation('offline_meeting_solicitation'),
  seriousSafety('serious_safety'),
  other('other'),
  minorInvolved('minor_involved', childSafety: true),
  childExploitation('child_exploitation', childSafety: true),
  csam('csam', childSafety: true),
  groomingSolicitation('grooming_solicitation', childSafety: true);

  const ReportCategory(this.wireName, {this.childSafety = false});

  final String wireName;

  /// Listed under "Child safety".
  final bool childSafety;
}

/// Where a report was made from (`POST /safety/reports` `source`).
enum ReportSource {
  profile('profile'),
  chat('chat'),
  call('call'),
  randomMatch('random_match'),
  story('story'),
  storyComment('story_comment');

  const ReportSource(this.wireName);

  final String wireName;
}

/// A report about another member.
class MemberReport extends Equatable {
  const MemberReport({
    required this.userId,
    required this.category,
    this.details = '',
    this.block = false,
    this.blockScope,
    this.conversationId,
    this.messageIds = const [],
    this.source,
    this.callId,
    this.storyCommentId,
  });

  final int userId;
  final ReportCategory category;

  /// Optional text; blank text is not sent.
  final String details;

  /// Also block the member.
  final bool block;

  /// How far to block when [block] is set (the server's default is all of
  /// LUVZY).
  final BlockScope? blockScope;

  /// A report from a chat: the conversation and the other member's messages
  /// to attach.
  final int? conversationId;
  final List<int> messageIds;

  /// Where the report was made from.
  final ReportSource? source;

  /// A report from a call, or about a story comment.
  final int? callId;
  final int? storyCommentId;

  @override
  List<Object?> get props => [
    userId,
    category,
    details,
    block,
    blockScope,
    conversationId,
    messageIds,
    source,
    callId,
    storyCommentId,
  ];
}

/// What the server did with a report.
class ReportResult extends Equatable {
  const ReportResult({
    required this.id,
    required this.duplicate,
    required this.blocked,
  });

  final int id;

  /// An open report for the same member and category already existed (the
  /// server answered 200 instead of 201).
  final bool duplicate;

  /// The member is now blocked (the report asked for it).
  final bool blocked;

  @override
  List<Object?> get props => [id, duplicate, blocked];
}
