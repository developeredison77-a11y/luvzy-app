import 'package:equatable/equatable.dart';

import '../../../domain/entities/blocked_member.dart';
import '../../../domain/entities/member_report.dart';

sealed class ReportMemberEvent extends Equatable {
  const ReportMemberEvent();

  @override
  List<Object?> get props => [];
}

final class ReportCategorySelected extends ReportMemberEvent {
  const ReportCategorySelected(this.category);

  final ReportCategory category;

  @override
  List<Object?> get props => [category];
}

final class ReportAlsoBlockChanged extends ReportMemberEvent {
  const ReportAlsoBlockChanged(this.block);

  final bool block;

  @override
  List<Object?> get props => [block];
}

/// Send the report. Ignored until a category is chosen.
/// The category and "also block" come from the state.
final class ReportSubmitted extends ReportMemberEvent {
  const ReportSubmitted({
    required this.userId,
    this.details = '',
    this.blockScope,
    this.conversationId,
    this.messageIds = const [],
    this.source,
    this.callId,
    this.storyCommentId,
  });

  final int userId;
  final String details;

  /// How far "also block" goes (null: the server's default, all of LUVZY).
  final BlockScope? blockScope;
  final int? conversationId;
  final List<int> messageIds;
  final ReportSource? source;
  final int? callId;
  final int? storyCommentId;

  @override
  List<Object?> get props => [
    userId,
    details,
    blockScope,
    conversationId,
    messageIds,
    source,
    callId,
    storyCommentId,
  ];
}
