import 'dart:async';

/// What the server said about Play billing for this app, shared between the
/// purchase bloc (which learns it from each purchase request) and the Play
/// billing implementation (which reads it when it connects).
class PlayBillingServerFlags {
  PlayBillingServerFlags({this.playSupported = true});

  /// False for a sideloaded Razorpay test build, which never buys through
  /// Play.
  final bool playSupported;

  /// `payments.play_billing.alternative_billing`: Razorpay may be offered
  /// next to Play (user choice billing).
  bool alternativeBilling = false;

  /// `payments.play_billing.enabled` as the last wallet summary said it, in
  /// memory only. Home reads it to decide, before its own request answers,
  /// whether a coin pack card is likely.
  bool playBillingEnabled = false;
}

/// Counts the purchase flows that are open on the Play sheet, so background
/// recovery leaves a purchase the user is in the middle of to its own flow.
class PlayPurchaseActivity {
  int _flows = 0;
  final _idle = StreamController<void>.broadcast(sync: true);

  bool get isActive => _flows > 0;

  /// Fires when the last open flow ends, so a recovery that waited for it can
  /// run.
  Stream<void> get idle => _idle.stream;

  void begin() => _flows++;

  void end() {
    if (_flows == 0) return;
    _flows--;
    if (_flows == 0) _idle.add(null);
  }

  /// Forgets every open flow (the session ended or changed).
  void reset() => _flows = 0;
}
