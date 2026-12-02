sealed class RazorpayEvent {
  const RazorpayEvent();
}

class RazorpaySuccess extends RazorpayEvent {
  const RazorpaySuccess({
    required this.paymentId,
    required this.orderId,
    required this.signature,
  });

  final String? paymentId;
  final String? orderId;
  final String? signature;
}

class RazorpayFailure extends RazorpayEvent {
  const RazorpayFailure({
    required this.code,
    required this.message,
    required this.cancelled,
    this.couldNotOpen = false,
  });

  final int? code;

  /// Razorpay's own text, as received (shown as is).
  final String? message;

  /// True when the user dismissed Checkout without paying.
  final bool cancelled;

  /// Checkout could not be opened at all (no text from Razorpay).
  final bool couldNotOpen;
}

class RazorpayExternalWallet extends RazorpayEvent {
  const RazorpayExternalWallet(this.walletName);

  final String? walletName;
}

/// Thin seam over the Razorpay plugin so purchase logic can be tested.
abstract interface class RazorpayGateway {
  Stream<RazorpayEvent> get events;

  void open(Map<String, Object?> options);

  void dispose();
}
