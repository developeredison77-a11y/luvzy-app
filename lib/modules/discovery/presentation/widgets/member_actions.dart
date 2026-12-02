import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/navigation/app_routes.dart';
import '../../../calls/domain/entities/call_record.dart';
import '../../../calls/domain/entities/call_target.dart';
import '../../../calls/live_call/presentation/start_call.dart';
import '../../domain/entities/member_profile.dart';

/// Offers a direct call to [member] (the calls module confirms, checks coins
/// and permissions). The rate shown is the member's, 0 meaning free.
void callMember(BuildContext context, MemberProfile member, CallType type) {
  final rate = type == CallType.video ? member.videoRate : member.audioRate;
  startCall(
    context,
    StartCallRequest.callee(
      member.id,
      type: type,
      peerName: member.name,
      peerPhoto: member.photoUrl,
      peerAge: member.age,
      rate: rate != null && rate > 0 ? rate : null,
      free: rate == 0,
    ),
  );
}

/// Opens the conversation with [member] in the chat module. The thread route
/// takes the member through `extra` (`participantId`, `name`, `photo`); the
/// chat module finds or creates the conversation.
void openChatWith(BuildContext context, MemberProfile member) {
  context.push(
    AppRoutes.threadFor('new'),
    extra: <String, Object?>{
      'participantId': member.id,
      'name': member.name,
      'photo': member.photoUrl,
    },
  );
}

/// Opens [member]'s profile. The page answers `true` when the member was
/// blocked there; [onBlocked] then removes them from the list.
Future<void> openMemberProfile(
  BuildContext context,
  MemberProfile member, {
  VoidCallback? onBlocked,
}) async {
  final blocked = await context.push<bool>(
    AppRoutes.memberProfileFor(member.id),
    extra: member,
  );
  if (blocked == true) onBlocked?.call();
}
