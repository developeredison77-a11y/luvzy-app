import '../../../../core/api/api_support.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/blocked_member.dart';
import '../../domain/entities/member_report.dart';

/// A blocked member from `GET /safety/blocked`.
class BlockedMemberModel extends BlockedMember {
  const BlockedMemberModel({
    required super.id,
    required super.name,
    super.age,
    super.photoUrl,
    super.blockedAt,
    super.scope,
  });

  factory BlockedMemberModel.fromJson(Object? json) {
    final map = asMap(json);
    final photo = asStringOrNull(map['photo']);
    return BlockedMemberModel(
      id: asInt(map['id']),
      name: asString(map['name']),
      age: asIntOrNull(map['age']),
      photoUrl: photo == null ? null : ApiSupport.resolveMediaUrl(photo),
      blockedAt: asDate(map['blocked_at']),
      scope: BlockScope.fromWire(map['scope']),
    );
  }
}

/// A page of blocked members (`data` + `meta`).
class BlockedMembersPageModel extends BlockedMembersPage {
  const BlockedMembersPageModel({
    required super.items,
    required super.currentPage,
    required super.lastPage,
    required super.total,
  });

  factory BlockedMembersPageModel.fromJson(Map<String, Object?> json) {
    final meta = asMap(json['meta']);
    return BlockedMembersPageModel(
      items: asList(json['data'])
          .map(BlockedMemberModel.fromJson)
          .where((member) => member.id > 0)
          .toList(growable: false),
      currentPage: asInt(meta['current_page'], 1),
      lastPage: asInt(meta['last_page'], 1),
      total: asInt(meta['total']),
    );
  }
}

/// The body `POST /safety/reports` takes for [report].
Map<String, Object?> reportBody(MemberReport report) {
  final details = report.details.trim();
  final scope = report.blockScope;
  final conversation = report.conversationId;
  return {
    'user_id': report.userId,
    'category': report.category.wireName,
    if (details.isNotEmpty) 'details': details,
    if (report.block) 'block': true,
    if (report.block && scope != null) 'block_scope': scope.wireName,
    if (conversation != null) 'conversation_id': conversation,
    if (conversation != null && report.messageIds.isNotEmpty)
      'message_ids': report.messageIds,
    if (report.source case final source?) 'source': source.wireName,
    if (report.callId case final callId?) 'call_id': callId,
    if (report.storyCommentId case final commentId?)
      'story_comment_id': commentId,
  };
}

/// The answer of `POST /safety/reports` (201 new, 200 duplicate).
class ReportResultModel extends ReportResult {
  const ReportResultModel({
    required super.id,
    required super.duplicate,
    required super.blocked,
  });

  factory ReportResultModel.fromJson(Map<String, Object?> json) =>
      ReportResultModel(
        id: asInt(asMap(json['data'])['id']),
        duplicate: asBool(json['duplicate']),
        blocked: asBool(json['blocked']),
      );
}
