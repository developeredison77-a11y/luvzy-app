import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/navigation/app_routes.dart';
import '../../../../core/utils/json_read.dart';

/// Path segment of [AppRoutes.thread] standing for "no conversation yet":
/// the thread opens (or creates) the conversation with the member in the
/// route `extra`.
const newThreadSegment = 'new';

/// Opens the chat with a member from any screen (profile, matches, calls).
/// The conversation is opened (created when needed) by the thread page;
/// [name] and [photoUrl] only fill its header while it loads.
void openChatWith(
  BuildContext context, {
  required int participantId,
  String? name,
  String? photoUrl,
}) => context.push(
  AppRoutes.threadFor(newThreadSegment),
  extra: {'participantId': participantId, 'name': name, 'photo': photoUrl},
);

/// What the thread route was opened with: a conversation id in the path, or
/// the member to chat with in `extra`
/// (`{'participantId': int, 'name': String?, 'photo': String?}`).
class ThreadRouteArgs {
  const ThreadRouteArgs({
    this.conversationId,
    this.participantId,
    this.name,
    this.photoUrl,
  });

  factory ThreadRouteArgs.from({String? pathId, Object? extra}) {
    final id = int.tryParse(pathId ?? '');
    final map = extra is Map ? asMap(extra) : const <String, Object?>{};
    return ThreadRouteArgs(
      conversationId: id != null && id > 0 ? id : null,
      participantId: asIntOrNull(map['participantId']),
      name: asStringOrNull(map['name']),
      photoUrl: asStringOrNull(map['photo']),
    );
  }

  final int? conversationId;
  final int? participantId;
  final String? name;
  final String? photoUrl;
}
