import 'dart:async';

import '../../../../core/api/api_exception.dart';
import '../../../../core/api/session_signal.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/realtime/realtime_hub.dart';
import '../../../../core/realtime/realtime_resource.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/account.dart';
import '../../domain/entities/otp.dart';
import '../../domain/entities/registration.dart';
import '../../domain/entities/session_change.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_data_source.dart';
import '../datasources/session_id_store.dart';
import '../models/account_model.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({
    required AuthRemoteDataSource remote,
    required RealtimeHub realtime,
    required SessionIdStore sessionIds,
  }) : _remote = remote,
       _realtime = realtime,
       _sessionIds = sessionIds {
    _signals = remote.sessionSignals.listen(_onSignal);
  }

  final AuthRemoteDataSource _remote;
  final RealtimeHub _realtime;
  final SessionIdStore _sessionIds;
  final _changes = StreamController<SessionChange>.broadcast();
  late final StreamSubscription<SessionSignal> _signals;
  Account? _account;
  Future<Account>? _refreshing;

  @override
  Stream<SessionChange> get sessionChanges => _changes.stream;

  @override
  Stream<void> watchAccountChanges() =>
      _realtime.changesOf(const {RealtimeResource.account});

  Future<void> dispose() async {
    await _signals.cancel();
    await _changes.close();
  }

  void _onSignal(SessionSignal signal) {
    switch (signal) {
      case SessionExpired(:final code, :final serverMessage):
        _account = null;
        _emit(
          SessionEnded(
            notice: SessionEnded.noticeFor(message: serverMessage, code: code),
          ),
        );
      case AccessGated(:final code):
        _emit(
          SessionLocked(switch (code) {
            AccessGated.hostTermsRequired => AccessLock.hostTermsRequired,
            AccessGated.accountDeactivated => AccessLock.deactivated,
            AccessGated.accountUnverified => AccessLock.unverified,
            _ => AccessLock.verificationPending,
          }),
        );
    }
  }

  void _emit(SessionChange change) {
    if (!_changes.isClosed) _changes.add(change);
  }

  @override
  Future<SessionRestore> restore() async {
    if (!await _remote.hasToken()) return const SessionNotFound();
    try {
      return SessionRestored(await _fetchAccount());
    } on ApiException catch (error) {
      if (error.kind == ApiErrorKind.unauthenticated) {
        return SessionRejected(
          notice: SessionEnded.noticeFor(
            message: error.serverMessage,
            code: error.code,
          ),
        );
      }
      // Unreachable or failing server: keep the token and carry on.
      return const SessionRestoredOffline();
    }
  }

  @override
  Future<Account> currentAccount({bool refresh = false}) async {
    final cached = _account;
    if (cached != null && !refresh) return cached;
    return guardApi(_fetchAccount);
  }

  @override
  Future<Account> refreshSession() {
    final running = _refreshing;
    if (running != null) return running;
    final future = guardApi(() async {
      final account = await _fetchAccount();
      // A sign-out while the request was running wins.
      if (!await _remote.hasToken()) {
        throw const Failure(FailureKind.unauthenticated);
      }
      _emit(SessionAccountUpdated(account));
      return account;
    });
    _refreshing = future;
    return future.whenComplete(() => _refreshing = null);
  }

  Future<Account> _fetchAccount() async {
    final account = AccountModel.fromJson(asMap((await _remote.me())['user']));
    if (account.id <= 0) {
      throw const ApiException(ApiErrorKind.badResponse);
    }
    _account = account;
    return account;
  }

  @override
  Future<OtpChallenge> requestLoginOtp(String phone) =>
      guardApi(() async => _challenge(await _remote.requestLoginOtp(phone)));

  @override
  Future<OtpVerification> verifyLoginOtp({
    required String phone,
    required String challengeId,
    required String otp,
  }) => guardApi(() async {
    final json = await _remote.verifyLoginOtp(
      phone: phone,
      challengeId: challengeId,
      otp: otp,
    );
    if (json['registration_required'] == true) {
      final token = asStringOrNull(json['registration_token']);
      if (token == null) throw const ApiException(ApiErrorKind.badResponse);
      return OtpRegistrationRequired(
        phone: phone,
        challengeId: asStringOrNull(json['challenge_id']) ?? challengeId,
        registrationToken: token,
      );
    }
    return OtpSignedIn(await _signIn(json));
  });

  @override
  Future<OtpChallenge> requestPhoneLinkOtp({
    required String email,
    required String password,
    required String phone,
  }) => guardApi(
    () async => _challenge(
      await _remote.requestPhoneLinkOtp(
        email: email,
        password: password,
        phone: phone,
      ),
    ),
  );

  @override
  Future<Account> verifyPhoneLinkOtp({
    required String phone,
    required String challengeId,
    required String otp,
  }) => guardApi(
    () async => _signIn(
      await _remote.verifyPhoneLinkOtp(
        phone: phone,
        challengeId: challengeId,
        otp: otp,
      ),
    ),
  );

  @override
  Future<Account> register(Registration registration) => guardApi(
    () async => _signIn(
      await _remote.register(AccountModel.registrationBody(registration)),
    ),
  );

  @override
  Future<void> completeSetup(ProfileSetup setup) async {
    final account = await currentAccount();
    await guardApi(
      () => _remote.updateProfile(
        AccountModel.setupBody(setup, account.city ?? ''),
      ),
    );
  }

  /// Stores the issued token and reports the sign-in.
  Future<Account> _signIn(Map<String, Object?> json) async {
    final token = asStringOrNull(json['token']);
    final account = AccountModel.fromJson(asMap(json['user']));
    if (token == null || account.id <= 0) {
      throw const ApiException(ApiErrorKind.badResponse);
    }
    await _remote.saveToken(token);
    await _sessionIds.begin();
    _account = account;
    _emit(SessionSignedIn(account));
    return account;
  }

  static OtpChallenge _challenge(Map<String, Object?> json) {
    final id = asStringOrNull(json['challenge_id']);
    if (id == null) throw const ApiException(ApiErrorKind.badResponse);
    return OtpChallenge(
      challengeId: id,
      serverMessage: asStringOrNull(json['message']),
    );
  }

  @override
  Future<String?> sessionId() => _sessionIds.read();

  @override
  Future<void> signOut() async {
    try {
      if (await _remote.hasToken()) await _remote.logout();
    } on Object {
      // Signing out never fails for the member: the token goes regardless.
    } finally {
      await _forget();
      _emit(const SessionEnded());
    }
  }

  @override
  Future<void> endSession({String? notice}) async {
    await _forget();
    final text = notice?.trim();
    _emit(SessionEnded(notice: text == null || text.isEmpty ? null : text));
  }

  Future<void> _forget() async {
    _account = null;
    await _sessionIds.clear();
    try {
      await _remote.clearToken();
    } on Object {
      // Storage failures must not keep the member signed in on screen.
    }
  }
}
