/// Machine-readable `code`s of refusals that come from a call being on:
/// the server's presence lock and the app's own sign-out refusal.
abstract final class CallLockCodes {
  /// `409` from `PATCH /home/presence` while a host is in an ongoing call.
  static const presenceLockedInCall = 'presence_locked_in_call';

  /// Sign out refused on the device while a call is in progress.
  static const signOutInCall = 'sign_out_in_call';
}
