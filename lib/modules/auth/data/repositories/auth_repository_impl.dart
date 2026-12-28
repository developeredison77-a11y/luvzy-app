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
  Future<Account>? _fetching;

  /// Bumped by every account write, realtime hint and session end. A request
  /// is shared only with callers that start in the same epoch, so nobody
  /// joins a request that began before a change.
  int _epoch = 0;
  int _refreshingEpoch = 0;
  int _fetchingEpoch = 0;

  /// Bumped when the session ends; a fetch that started earlier never caches
  /// its account.
  int _sessionGen = 0;

  @override
  Stream<SessionChange> get sessionChanges => _changes.stream;

  @override
  Stream<void> watchAccountChanges() => _realtime
      .changesOf(const {RealtimeResource.account}, ownChannelOnly: true)
      .map((event) {
        // Before listeners refetch: the hint made older requests stale.
        _epoch++;
        return event;
      });

  Future<void> dispose() async {
    await _signals.cancel();
    await _changes.close();
  }

  void _onSignal(SessionSignal signal) {
    switch (signal) {
      case SessionExpired(:final code, :final serverMessage):
        _reset();
        _emit(
          SessionEnded(
            notice: SessionEnded.noticeFor(message: serverMessage, code: code),
          ),
        );
      case AccessGated(:final code):
        // The account changed: nobody may join an older read.
        _epoch++;
        _emit(
          SessionLocked(switch (code) {
            AccessGated.hostTermsRequired => AccessLock.hostTermsRequired,
            AccessGated.accountDeactivated => AccessLock.deactivated,
            AccessGated.accountUnverified => AccessLock.unverified,
            AccessGated.dateOfBirthRequired => AccessLock.dateOfBirthRequired,
            AccessGated.ageRestricted => AccessLock.ageRestricted,
            _ => AccessLock.verificationPending,
          }),
        );
      case TermsAcceptanceRequired():
        _epoch++;
        _emit(const SessionTermsRequired());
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
    // A forced refresh always asks the server: its caller wants data newer
    // than a change it just saw (a profile write or hint that this repository
    // does not track), which a request already running might predate.
    if (refresh) return guardApi(_fetchAccount);
    // Concurrent first reads share one request, unless something changed
    // since it started; the next call after it ends starts anew.
    final running = _fetching;
    if (running != null && _fetchingEpoch == _epoch) return running;
    final future = guardApi(_fetchAccount);
    _fetching = future;
    _fetchingEpoch = _epoch;
    return future.whenComplete(() {
      if (identical(_fetching, future)) _fetching = null;
    });
  }

  @override
  Future<Account> refreshSession() {
    final running = _refreshing;
    if (running != null && _refreshingEpoch == _epoch) return running;
    final future = guardApi(() async {
      final Account account;
      try {
        account = await _fetchAccount();
      } finally {
        _epoch++;
      }
      // A sign-out while the request was running wins.
      if (!await _remote.hasToken()) {
        throw const Failure(FailureKind.unauthenticated);
      }
      _emit(SessionAccountUpdated(account));
      return account;
    });
    _refreshing = future;
    _refreshingEpoch = _epoch;
    return future.whenComplete(() {
      if (identical(_refreshing, future)) _refreshing = null;
    });
  }

  /// Drops the cached account and every shared request.
  void _reset() {
    _epoch++;
    _sessionGen++;
    _account = null;
    _fetching = null;
    _refreshing = null;
  }

  Future<Account> _fetchAccount() async {
    final gen = _sessionGen;
    final account = AccountModel.fromJson(asMap((await _remote.me())['user']));
    if (account.id <= 0) {
      throw const ApiException(ApiErrorKind.badResponse);
    }
    if (gen == _sessionGen) _account = account;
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
    try {
      await guardApi(
        () => _remote.updateProfile(
          AccountModel.setupBody(setup, account.city ?? ''),
        ),
      );
    } finally {
      _epoch++;
    }
  }

  @override
  Future<void> confirmDateOfBirth(DateTime dateOfBirth) async {
    try {
      await guardApi(
        () => _remote.confirmDateOfBirth(
          AccountModel.dateOfBirthBody(dateOfBirth),
        ),
      );
    } finally {
      _epoch++;
    }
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
    _epoch++;
    _sessionGen++;
    _fetching = null;
    _refreshing = null;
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
    _reset();
    await _sessionIds.clear();
    try {
      await _remote.clearToken();
    } on Object {
      // Storage failures must not keep the member signed in on screen.
    }
  }
}
