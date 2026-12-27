import '../../../../core/errors/call_lock_codes.dart';
import '../../../../core/errors/failure.dart';
import '../repositories/auth_repository.dart';

/// Signs out: tells the server, then always forgets the token. The auth gate
/// returns the app to the welcome page.
///
/// Never during a call: while [callInProgress] says so, the call keeps
/// running and this fails with [CallLockCodes.signOutInCall] (every sign-out
/// button goes through here).
class SignOut {
  const SignOut(this._repository, {bool Function()? callInProgress})
    : _callInProgress = callInProgress;

  final AuthRepository _repository;
  final bool Function()? _callInProgress;

  Future<void> call() async {
    if (_callInProgress?.call() ?? false) {
      throw const Failure(
        FailureKind.conflict,
        code: CallLockCodes.signOutInCall,
      );
    }
    await _repository.signOut();
  }
}
