import '../entities/blocked_member.dart';
import '../entities/member_report.dart';

/// Blocking, reporting and closing the account
/// (`luvzy-backend/docs/member-safety-account-api.md`). Throws `Failure`.
abstract interface class SafetyRepository {
  /// Full blocks and messages-only blocks, newest first.
  Future<BlockedMembersPage> blockedMembers({
    required int page,
    required int perPage,
  });

  Future<void> block(int userId, BlockScope scope);

  /// Idempotent: unblocking someone who is not blocked still succeeds.
  Future<void> unblock(int userId, BlockScope scope);

  Future<ReportResult> report(MemberReport report);

  /// Closes the account and forgets the local token. Returns the server's
  /// confirmation message, if any.
  Future<String?> closeAccount({String reason = ''});

  /// Fires when the blocked list may have changed (realtime `safety`).
  Stream<void> watchChanges();
}

/// Told when the account was closed, after the local token was dropped, so
/// the session can end (for example the auth module signing out with the
/// server's [serverMessage] as notice). Optional: registered by whoever owns
/// the session.
abstract interface class AccountClosedHandler {
  Future<void> accountClosed(String? serverMessage);
}
