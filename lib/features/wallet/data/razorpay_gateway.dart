import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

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
  });
  final int? code;
  final String? message;

  /// True when the user dismissed Checkout without paying.
  final bool cancelled;
}

class RazorpayExternalWallet extends RazorpayEvent {
  const RazorpayExternalWallet(this.walletName);
  final String? walletName;
}

/// Thin seam over the Razorpay plugin so purchase logic can be unit tested.
abstract class RazorpayGateway {
  Stream<RazorpayEvent> get events;
  void open(Map<String, Object?> options);
  void dispose();
}

/// Compile-time lock. Razorpay Checkout is compiled out of store builds unless
/// they are built with `--dart-define=LUVZY_RAZORPAY_CHECKOUT=true`. This is
/// the app half of the double lock; the server half is the platform flag.
const bool kRazorpayCheckoutCompiledIn = bool.fromEnvironment(
  'LUVZY_RAZORPAY_CHECKOUT',
  defaultValue: false,
);

/// Whether this build may open Razorpay Checkout. Tests override it.
final razorpayCheckoutEnabledProvider = Provider<bool>(
  (ref) => kRazorpayCheckoutCompiledIn,
);

/// Stands in for the plugin while the lock is off: never touches Razorpay.
class DisabledRazorpayGateway implements RazorpayGateway {
  const DisabledRazorpayGateway();
  @override
  Stream<RazorpayEvent> get events => const Stream.empty();
  @override
  void open(Map<String, Object?> options) {}
  @override
  void dispose() {}
}

final razorpayGatewayProvider = Provider<RazorpayGateway>((ref) {
  if (!ref.watch(razorpayCheckoutEnabledProvider)) {
    return const DisabledRazorpayGateway();
  }
  final gateway = PluginRazorpayGateway();
  ref.onDispose(gateway.dispose);
  return gateway;
});

class PluginRazorpayGateway implements RazorpayGateway {
  PluginRazorpayGateway() {
    _razorpay
      ..on(Razorpay.EVENT_PAYMENT_SUCCESS, _onSuccess)
      ..on(Razorpay.EVENT_PAYMENT_ERROR, _onError)
      ..on(Razorpay.EVENT_EXTERNAL_WALLET, _onWallet);
  }

  final _razorpay = Razorpay();
  final _controller = StreamController<RazorpayEvent>.broadcast();

  @override
  Stream<RazorpayEvent> get events => _controller.stream;

  void _onSuccess(PaymentSuccessResponse response) => _controller.add(
    RazorpaySuccess(
      paymentId: response.paymentId,
      orderId: response.orderId,
      signature: response.signature,
    ),
  );

  void _onError(PaymentFailureResponse response) => _controller.add(
    RazorpayFailure(
      code: response.code,
      message: response.message,
      cancelled: response.code == Razorpay.PAYMENT_CANCELLED,
    ),
  );

  void _onWallet(ExternalWalletResponse response) =>
      _controller.add(RazorpayExternalWallet(response.walletName));

  @override
  void open(Map<String, Object?> options) {
    try {
      _razorpay.open(Map<String, dynamic>.of(options));
    } catch (error) {
      debugPrint('Razorpay checkout could not open: $error');
      _controller.add(
        RazorpayFailure(
          code: Razorpay.UNKNOWN_ERROR,
          message: 'Payment checkout could not be opened.',
          cancelled: false,
        ),
      );
    }
  }

  @override
  void dispose() {
    _razorpay.clear();
    _controller.close();
  }
}
