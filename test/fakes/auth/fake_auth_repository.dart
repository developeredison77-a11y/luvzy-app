import 'dart:async';

import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/modules/auth/domain/entities/account.dart';
import 'package:luvzy_app/modules/auth/domain/entities/otp.dart';
import 'package:luvzy_app/modules/auth/domain/entities/registration.dart';
import 'package:luvzy_app/modules/auth/domain/entities/session_change.dart';
import 'package:luvzy_app/modules/auth/domain/repositories/auth_repository.dart';

/// Scriptable [AuthRepository]: set the next answers, push session changes
/// with [emit] and account updates with [accountChanged].
class FakeAuthRepository implements AuthRepository {
  final changes = StreamController<SessionChange>.broadcast();
  final accountChangesController = StreamController<void>.broadcast();

  /// The answer of [restore].
  Future<SessionRestore> Function() onRestore = () async =>
      const SessionNotFound();

  /// The answer of [refreshSession]; reported as [SessionAccountUpdated]
  /// when it succeeds (like the real repository).
  Future<Account> Function() onRefresh = () async =>
      throw const Failure(FailureKind.network);

  Future<OtpChallenge> Function(String phone) onRequestLoginOtp = (_) async =>
      const OtpChallenge(challengeId: 'challenge-1');
  Future<OtpChallenge> Function(String email, String password, String phone)
  onRequestPhoneLinkOtp = (_, _, _) async =>
      const OtpChallenge(challengeId: 'challenge-link');
  Future<OtpVerification> Function(String phone, String challenge, String otp)
  onVerifyLoginOtp = (_, _, _) async => const OtpSignedIn(testBoy);
  Future<Account> Function(String phone, String challenge, String otp)
  onVerifyPhoneLinkOtp = (_, _, _) async => testBoy;
  Future<Account> Function(Registration registration) onRegister = (_) async =>
      testBoy;
  Future<void> Function(ProfileSetup setup) onCompleteSetup = (_) async {};

  Future<void> Function(DateTime date) onConfirmDateOfBirth = (_) async {};
  final confirmedDates = <DateTime>[];

  /// Runs before [signOut] ends the session (throw to fail it).
  Future<void> Function()? onSignOut;

  int refreshCalls = 0;
  int signOutCalls = 0;
  final requestedPhones = <String>[];
  final linkRequests = <List<String>>[];
  final verifications = <List<String>>[];
  final registrations = <Registration>[];
  final setups = <ProfileSetup>[];
  final endedNotices = <String?>[];

  void emit(SessionChange change) => changes.add(change);

  void accountChanged() => accountChangesController.add(null);

  Future<void> dispose() async {
    await changes.close();
    await accountChangesController.close();
  }

  @override
  Stream<SessionChange> get sessionChanges => changes.stream;

  @override
  Stream<void> watchAccountChanges() => accountChangesController.stream;

  @override
  Future<SessionRestore> restore() => onRestore();

  @override
  Future<Account> currentAccount({bool refresh = false}) => onRefresh();

  @override
  Future<Account> refreshSession() async {
    refreshCalls++;
    final account = await onRefresh();
    emit(SessionAccountUpdated(account));
    return account;
  }

  @override
  Future<OtpChallenge> requestLoginOtp(String phone) {
    requestedPhones.add(phone);
    return onRequestLoginOtp(phone);
  }

  @override
  Future<OtpChallenge> requestPhoneLinkOtp({
    required String email,
    required String password,
    required String phone,
  }) {
    linkRequests.add([email, password, phone]);
    return onRequestPhoneLinkOtp(email, password, phone);
  }

  @override
  Future<OtpVerification> verifyLoginOtp({
    required String phone,
    required String challengeId,
    required String otp,
  }) {
    verifications.add([phone, challengeId, otp]);
    return onVerifyLoginOtp(phone, challengeId, otp);
  }

  @override
  Future<Account> verifyPhoneLinkOtp({
    required String phone,
    required String challengeId,
    required String otp,
  }) {
    verifications.add([phone, challengeId, otp]);
    return onVerifyPhoneLinkOtp(phone, challengeId, otp);
  }

  @override
  Future<Account> register(Registration registration) {
    registrations.add(registration);
    return onRegister(registration);
  }

  @override
  Future<void> completeSetup(ProfileSetup setup) {
    setups.add(setup);
    return onCompleteSetup(setup);
  }

  @override
  Future<void> confirmDateOfBirth(DateTime dateOfBirth) {
    confirmedDates.add(dateOfBirth);
    return onConfirmDateOfBirth(dateOfBirth);
  }

  /// The answer of [sessionId].
  String? currentSessionId = 'session-1';

  @override
  Future<String?> sessionId() async => currentSessionId;

  @override
  Future<void> signOut() async {
    signOutCalls++;
    await onSignOut?.call();
    emit(const SessionEnded());
  }

  @override
  Future<void> endSession({String? notice}) async {
    endedNotices.add(notice);
    emit(SessionEnded(notice: notice));
  }
}

const testBoy = Account(id: 1, name: 'Ravi Kumar', role: Account.roleBoy);

const testDeactivatedBoy = Account(
  id: 4,
  name: 'Kiran Das',
  role: Account.roleBoy,
  lock: AccountLock.deactivated,
);

const testUnverifiedGirl = Account(
  id: 5,
  name: 'Divya Menon',
  role: Account.roleGirl,
  lock: AccountLock.unverified,
  hostTerms: HostTermsStatus(accepted: true, currentVersion: '2026-11-24'),
);

const testPendingGirl = Account(
  id: 2,
  name: 'Ananya Rao',
  role: Account.roleGirl,
  verificationPending: true,
  hostTerms: HostTermsStatus(accepted: false, currentVersion: '2026-11-24'),
);

const testHostTermsGirl = Account(
  id: 3,
  name: 'Meera Nair',
  role: Account.roleGirl,
  hostTerms: HostTermsStatus(
    accepted: false,
    currentVersion: '2026-11-24',
    acceptedVersion: '2026-01-01',
  ),
);

const testActiveGirl = Account(
  id: 3,
  name: 'Meera Nair',
  role: Account.roleGirl,
  hostTerms: HostTermsStatus(
    accepted: true,
    currentVersion: '2026-11-24',
    acceptedVersion: '2026-11-24',
  ),
);

/// `user` JSON as `/auth/me` and the sign-in answers send it.
Map<String, Object?> userJson({
  int id = 7,
  String name = 'Ananya',
  String profileType = 'girl',
  String? city = 'Kochi',
  String verification = 'verified',
  String? accountLock,
  Map<String, Object?>? hostTerms,
  String? ageCheck,
}) => {
  'id': id,
  'name': name,
  'email': null,
  'profile_type': profileType,
  'date_of_birth': null,
  'city': city,
  'notifications_enabled': true,
  'explore_visible': true,
  'verification_status': verification,
  'account_lock': accountLock,
  'host_terms': hostTerms,
  'age_check': ageCheck,
};

Map<String, Object?> hostTermsJson({
  String status = 'required',
  String version = '2026-11-24',
}) => {
  'status': status,
  'current_version': version,
  'accepted_version': status == 'accepted' ? version : null,
  'accepted_at': status == 'accepted' ? '2026-11-25T10:00:00+00:00' : null,
};
