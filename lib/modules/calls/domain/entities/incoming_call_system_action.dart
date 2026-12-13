import 'package:equatable/equatable.dart';

/// What the system (the Android incoming-call notification) asks the app to
/// do about a call.
enum IncomingCallSystemActionKind {
  /// The member tapped Answer: go straight into the call.
  answer,

  /// The member tapped the notification: show the in-app ring.
  show,

  /// The member tapped Decline (the native side already told the server).
  decline,

  /// A push announced a call while the app is in the foreground: poll now.
  hint;

  /// The wire name sent by the native side; null when unknown.
  static IncomingCallSystemActionKind? parse(Object? value) {
    for (final kind in values) {
      if (kind.name == value) return kind;
    }
    return null;
  }
}

/// One [kind] of request about call [callId].
class IncomingCallSystemAction extends Equatable {
  const IncomingCallSystemAction(this.kind, this.callId);

  final IncomingCallSystemActionKind kind;
  final int callId;

  @override
  List<Object?> get props => [kind, callId];
}
