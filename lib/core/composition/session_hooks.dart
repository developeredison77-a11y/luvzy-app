import 'package:equatable/equatable.dart';

/// The signed-in member, as other parts of the app need to know it when a
/// session starts or changes.
class SessionContext extends Equatable {
  const SessionContext({
    required this.userId,
    required this.role,
    required this.isActive,
  });

  final int userId;

  /// Account type from the backend: `boy` or `girl`.
  final String role;

  /// True when the account is past every gate (not waiting for verification
  /// and no Host Terms to accept).
  final bool isActive;

  @override
  List<Object?> get props => [userId, role, isActive];
}

typedef SessionStartedHook = Future<void> Function(SessionContext session);
typedef SessionEndedHook = Future<void> Function();

/// Session lifecycle callbacks. The auth module calls [started] when a
/// session starts or its gate changes, and [ended] when it ends;
/// `injection_container.dart` wires the realtime hub and every module's
/// `AppModule.onSessionStarted` / `onSessionEnded` here.
class SessionHooks {
  SessionHooks({
    List<SessionStartedHook> onStarted = const [],
    List<SessionEndedHook> onEnded = const [],
  }) : _onStarted = List.unmodifiable(onStarted),
       _onEnded = List.unmodifiable(onEnded);

  final List<SessionStartedHook> _onStarted;
  final List<SessionEndedHook> _onEnded;

  /// Runs every start hook. One failing hook never stops the others.
  Future<void> started(SessionContext session) async {
    for (final hook in _onStarted) {
      try {
        await hook(session);
      } on Object {
        // A hook's own failure must not block sign-in.
      }
    }
  }

  /// Runs every end hook. One failing hook never stops the others.
  Future<void> ended() async {
    for (final hook in _onEnded) {
      try {
        await hook();
      } on Object {
        // A hook's own failure must not block sign-out.
      }
    }
  }
}
