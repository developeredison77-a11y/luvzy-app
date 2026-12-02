import 'package:equatable/equatable.dart';

/// Things that happened on calls which other parts of the app react to
/// (wallet balance, the call log, the host's online status). Published by
/// the calls blocs, read with `WatchCallActivity`.
sealed class CallActivity extends Equatable {
  const CallActivity();

  @override
  List<Object?> get props => [];
}

/// The server reported the caller's coin balance during a call.
final class CallBalanceReported extends CallActivity {
  const CallBalanceReported(this.balance);

  final int balance;

  @override
  List<Object?> get props => [balance];
}

/// A call finished (any reason). Wallet and call history may have changed.
final class CallFinished extends CallActivity {
  const CallFinished();
}

/// A ringing incoming call went away without being answered here. The
/// server sets a host offline after several unanswered calls, so her
/// online status may have changed.
final class IncomingRingEnded extends CallActivity {
  const IncomingRingEnded();
}

/// Incoming-call listening (re)started (sign-in, back to the foreground,
/// out of a call). Her online status may have changed meanwhile.
final class IncomingListeningResumed extends CallActivity {
  const IncomingListeningResumed();
}
