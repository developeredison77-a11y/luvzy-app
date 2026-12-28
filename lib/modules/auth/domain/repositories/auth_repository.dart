import '../entities/account.dart';
import '../entities/otp.dart';
import '../entities/registration.dart';
import '../entities/session_change.dart';

/// Sign-in, the session and the member's own account. Every method throws a
/// `Failure` when it fails.
abstract interface class AuthRepository {
  /// Session events: sign-in, account re-reads, expiry and gates.
  Stream<SessionChange> get sessionChanges;

  /// Fires when the server says the account changed (realtime), or after
  /// the live connection came back.
  Stream<void> watchAccountChanges();

  /// Checks the stored token with `GET /auth/me`.
  Future<SessionRestore> restore();

  /// The signed-in account: the last one read, or `GET /auth/me` when none
  /// was read yet or [refresh] is true. Never reports on [sessionChanges].
  Future<Account> currentAccount({bool refresh = false});

  /// Reads the account again and reports it on [sessionChanges]. Calls made
  /// while one is running share it.
  Future<Account> refreshSession();

  /// `POST /auth/otp/request` for [phone] (E.164).
  Future<OtpChallenge> requestLoginOtp(String phone);

  /// `POST /auth/otp/verify`. Stores the token when the number has an
  /// account.
  Future<OtpVerification> verifyLoginOtp({
    required String phone,
    required String challengeId,
    required String otp,
  });

  /// `POST /auth/phone/link/request` for an account created on the website.
  Future<OtpChallenge> requestPhoneLinkOtp({
    required String email,
    required String password,
    required String phone,
  });

  /// `POST /auth/phone/link/verify`. Stores the token.
  Future<Account> verifyPhoneLinkOtp({
    required String phone,
    required String challengeId,
    required String otp,
  });

  /// `POST /auth/register`. Stores the token.
  Future<Account> register(Registration registration);

  /// Saves the first-profile details (`PATCH /home/profile`).
  Future<void> completeSetup(ProfileSetup setup);

  /// `POST /profile/date-of-birth`: confirms the member's date of birth once.
  Future<void> confirmDateOfBirth(DateTime dateOfBirth);

  /// `POST /auth/logout`; the token is forgotten even when that fails.
  Future<void> signOut();

  /// An opaque id of the current sign-in (new at every login or
  /// registration, kept across app restarts), or null when unknown.
  Future<String?> sessionId();

  /// Forgets the token without calling the server (for example after the
  /// account was deleted) and ends the session with [notice].
  Future<void> endSession({String? notice});
}
