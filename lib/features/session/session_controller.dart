import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/customer_api.dart';
import '../../core/utils/json_read.dart';
import '../profile/domain/entities/demo_state.dart';
import '../profile/presentation/state/demo_controller.dart';

enum SessionStatus { unknown, authenticated, unauthenticated }

@immutable
class SessionUser {
  const SessionUser({
    required this.id,
    required this.name,
    required this.profileType,
    this.city,
    this.photo,
  });
  factory SessionUser.fromJson(Map<String, Object?> json) => SessionUser(
    id: asInt(json['id']),
    name: asString(json['name']),
    profileType: asString(json['profile_type'], 'boy'),
    city: asStringOrNull(json['city']),
    photo: asStringOrNull(json['photo']),
  );
  final int id;
  final String name;
  final String profileType;
  final String? city;
  final String? photo;
  DemoRole get role => profileType == 'girl' ? DemoRole.girl : DemoRole.boy;
}

@immutable
class SessionState {
  const SessionState(this.status, [this.user, this.notice]);
  final SessionStatus status;

  /// Null while offline at startup with a stored token.
  final SessionUser? user;

  /// One-time message for the signed-out screens (for example "Your account
  /// is not active."). Shown once, then cleared with
  /// [SessionController.clearNotice].
  final String? notice;
  bool get isAuthenticated => status == SessionStatus.authenticated;
}

final sessionControllerProvider =
    NotifierProvider<SessionController, SessionState>(SessionController.new);

class SessionController extends Notifier<SessionState> {
  StreamSubscription<ApiUnauthorized>? _unauthorized;

  @override
  SessionState build() {
    _unauthorized = ref.watch(customerApiProvider).unauthorized.listen(_expire);
    ref.onDispose(() => _unauthorized?.cancel());
    return const SessionState(SessionStatus.unknown);
  }

  /// Resolves the stored token on startup: valid token -> authenticated,
  /// rejected token -> cleared and unauthenticated. If the server cannot be
  /// reached the token is kept and the member continues on cached local state
  /// until a request is actually rejected.
  Future<void> bootstrap() async {
    final api = ref.read(customerApiProvider);
    final demo = ref.read(demoControllerProvider.notifier);
    await demo.restored;
    if (!await api.hasToken()) {
      _setUnauthenticated(demo);
      return;
    }
    try {
      final json = await api.me();
      final user = SessionUser.fromJson(json);
      demo.syncAccount(role: user.role, name: user.name, city: user.city);
      state = SessionState(SessionStatus.authenticated, user);
    } on CustomerApiException catch (error) {
      if (error.isUnauthorized) {
        _setUnauthenticated(
          demo,
          notice: _noticeFor(
            message: error.fromApi ? error.message : null,
            code: error.code,
          ),
        );
      } else {
        state = const SessionState(SessionStatus.authenticated);
      }
    }
  }

  /// Called after OTP login, phone link or registration issued a token.
  void markAuthenticated(Map<String, Object?> userJson, {String? contact}) {
    final user = SessionUser.fromJson(userJson);
    final demo = ref.read(demoControllerProvider.notifier);
    demo.signIn(role: user.role, contact: contact);
    demo.setSetting('notifications', userJson['notifications_enabled'] == true);
    state = SessionState(SessionStatus.authenticated, user);
  }

  /// Called after an explicit logout (the token is already cleared).
  void markSignedOut() =>
      _setUnauthenticated(ref.read(demoControllerProvider.notifier));

  /// Called after `POST /account/deletion` succeeded (the token is already
  /// cleared). Also drops the preferences kept on this device.
  Future<void> markAccountClosed(String message) async {
    final demo = ref.read(demoControllerProvider.notifier);
    await demo.clearLocalData();
    state = SessionState(SessionStatus.unauthenticated, null, message);
  }

  /// Marks the signed-out notice as shown.
  void clearNotice() {
    if (state.notice == null) return;
    state = SessionState(state.status, state.user);
  }

  void _expire(ApiUnauthorized event) {
    // Several in-flight requests can be rejected together; announce once.
    if (state.status == SessionStatus.unauthenticated) return;
    _setUnauthenticated(
      ref.read(demoControllerProvider.notifier),
      notice: _noticeFor(message: event.message, code: event.code),
    );
  }

  /// A bare expired or revoked token is not worth announcing; a specific
  /// reason such as a suspended or closed account is, and the server marks
  /// those with a `code` (for example `account_inactive`). The text itself is
  /// localized, so it is shown but never compared.
  ///
  /// Servers that predate the `code` send the bare Laravel 401 as the only
  /// message-only body without a reason; [_bareUnauthenticated] keeps that
  /// case quiet until every deployment sends codes.
  static String? _noticeFor({String? message, String? code}) {
    final text = message?.trim() ?? '';
    if (text.isEmpty) return null;
    if (code != null && code.isNotEmpty) return text;
    return text == _bareUnauthenticated ? null : text;
  }

  /// Laravel's own body for an unauthenticated request (never localized).
  static const _bareUnauthenticated = 'Unauthenticated.';

  void _setUnauthenticated(DemoController demo, {String? notice}) {
    demo.signOut();
    state = SessionState(SessionStatus.unauthenticated, null, notice);
  }
}
