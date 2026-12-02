import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/text/text.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../domain/entities/call_target.dart';
import 'bloc/active_call_bloc.dart';
import 'bloc/active_call_event.dart';

/// Offers and places an outgoing call. The entry point for every screen
/// that calls someone (Calls page, member profiles, chats):
///
/// ```dart
/// startCall(context, StartCallRequest.callee(member.id,
///     type: CallType.video, peerName: member.name, rate: member.videoRate,
///     balance: walletBalance));
/// ```
///
/// The app-scoped call checks that calling is on, offers coin packs when
/// the given balance cannot pay the given rate, asks the member to confirm,
/// asks for microphone/camera access and opens the live call screen; every
/// refusal is explained by the app (see `IncomingCallHost`). The launching
/// widget may go away meanwhile.
void startCall(BuildContext context, StartCallRequest request) {
  final bloc = context.read<ActiveCallBloc>();
  if (bloc.state.isActive) {
    AppToast.info(context, appText.callsSessionAlreadyOnCall);
    return;
  }
  bloc.add(OutgoingCallRequested(request));
}
