import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../auth/domain/usecases/get_session_id.dart';
import '../../../domain/entities/missing_permission.dart';
import '../../../domain/usecases/claim_permissions_prompt_session.dart';
import '../../../domain/usecases/get_missing_permissions.dart';
import 'permissions_prompt_trigger_event.dart';
import 'permissions_prompt_trigger_state.dart';

/// Decides when the permissions page opens on top of Home: once per login or
/// registration, when the member first reaches Home and at least one
/// permission is off. An app restart inside the same sign-in never opens it
/// again (the session id is remembered on the device); a new sign-in, even
/// in the same app run, is a new session. It never opens during
/// registration (it only reacts to Home).
class PermissionsPromptTriggerBloc
    extends Bloc<PermissionsPromptTriggerEvent, PermissionsPromptTriggerState> {
  PermissionsPromptTriggerBloc({
    required GetSessionId getSessionId,
    required ClaimPermissionsPromptSession claimSession,
    required GetMissingPermissions getMissing,
  }) : _getSessionId = getSessionId,
       _claimSession = claimSession,
       _getMissing = getMissing,
       super(const PermissionsPromptTriggerIdle()) {
    on<PermissionsPromptHomeReached>(_onHomeReached);
  }

  final GetSessionId _getSessionId;
  final ClaimPermissionsPromptSession _claimSession;
  final GetMissingPermissions _getMissing;

  /// The session already looked at in this app run.
  String? _handledSession;
  bool _busy = false;

  Future<void> _onHomeReached(
    PermissionsPromptHomeReached event,
    Emitter<PermissionsPromptTriggerState> emit,
  ) async {
    // Home is reported on every route change while it is showing.
    if (_busy) return;
    _busy = true;
    try {
      final sessionId = await _getSessionId();
      if (sessionId == null || sessionId == _handledSession) return;
      // Decide before claiming: when the role is not known yet (the account
      // is still loading) the session stays unclaimed and the next Home
      // arrival tries again, so a girl whose only missing item is
      // full-screen calls is never claimed with nothing shown.
      final List<MissingPermission> missing;
      try {
        missing = await _getMissing();
      } on MemberRoleUnknown {
        return;
      }
      _handledSession = sessionId;
      if (!await _claimSession(sessionId)) return;
      if (isClosed || missing.isEmpty) return;
      emit(PermissionsPromptTriggerDue(sessionId));
    } finally {
      _busy = false;
    }
  }
}
