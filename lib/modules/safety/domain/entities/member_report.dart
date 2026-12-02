import 'package:equatable/equatable.dart';

import 'blocked_member.dart';

/// The categories `POST /safety/reports` accepts (backend
/// `StoreUserReportRequest::CATEGORIES`, website `SafetyReportCategory`).
enum ReportCategory {
  spam('spam'),
  harassment('harassment'),
  impersonation('impersonation'),
  inappropriateContent('inappropriate_content'),
  other('other');

  const ReportCategory(this.wireName);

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

  @override
  List<Object?> get props => [
    userId,
    category,
    details,
    block,
    blockScope,
    conversationId,
    messageIds,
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
