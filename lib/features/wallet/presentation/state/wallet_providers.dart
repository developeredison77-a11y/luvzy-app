import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/text/english_text.dart';
import '../../../../core/network/customer_api.dart';
import '../../../../core/utils/uuid.dart';
import '../../../session/session_controller.dart';
import '../../data/alternative_billing.dart';
import '../../data/razorpay_gateway.dart';
import '../../data/wallet_models.dart';
import '../../data/wallet_repository.dart';

/// Server wallet (balance + whether payments are available). `null` while
/// signed out. Header, wallet and call screens all read the balance from here.
final walletProvider = AsyncNotifierProvider<WalletNotifier, WalletSummary?>(
  WalletNotifier.new,
);

/// Latest known server balance, or null until it has loaded.
final walletBalanceProvider = Provider<int?>(
  (ref) => ref.watch(walletProvider).valueOrNull?.balance,
);

class WalletNotifier extends AsyncNotifier<WalletSummary?> {
  @override
  Future<WalletSummary?> build() async {
    final signedIn = ref.watch(
      sessionControllerProvider.select((session) => session.isAuthenticated),
    );
    if (!signedIn) return null;
    return ref.read(walletRepositoryProvider).wallet();
  }

  Future<void> refresh() async {
    final signedIn = ref.read(sessionControllerProvider).isAuthenticated;
    if (!signedIn) return;
    try {
      final summary = await ref.read(walletRepositoryProvider).wallet();
      state = AsyncData(summary);
    } on CustomerApiException {
      // Keep the last known balance; the next refresh will retry.
    }
  }

  /// Applies a balance reported by the server in another response (verify,
  /// call billing) without another round trip.
  void applyBalance(int balance) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(
      WalletSummary(balance: balance, payments: current.payments),
    );
  }
}

/// True when this build may sell coins at all: the compile-time lock is on and
/// the server reports payments enabled. Both must hold.
final coinCheckoutAvailableProvider = Provider<bool>((ref) {
  if (!ref.watch(razorpayCheckoutEnabledProvider)) return false;
  return ref.watch(walletProvider).valueOrNull?.payments.enabled ?? false;
});

final coinPackagesProvider = FutureProvider.autoDispose<List<CoinPackage>>(
  (ref) => ref.watch(walletRepositoryProvider).packages(),
);

@immutable
class TransactionsState {
  const TransactionsState({
    this.items = const [],
    this.meta = const PageMeta(currentPage: 0, lastPage: 1),
    this.loading = true,
    this.loadingMore = false,
    this.error,
  });
  final List<WalletTransaction> items;
  final PageMeta meta;
  final bool loading;
  final bool loadingMore;
  final String? error;
  bool get hasMore => meta.hasMore;
  bool get isEmpty => !loading && error == null && items.isEmpty;

  TransactionsState copyWith({
    List<WalletTransaction>? items,
    PageMeta? meta,
    bool? loading,
    bool? loadingMore,
    Object? error = _keep,
  }) => TransactionsState(
    items: items ?? this.items,
    meta: meta ?? this.meta,
    loading: loading ?? this.loading,
    loadingMore: loadingMore ?? this.loadingMore,
    error: identical(error, _keep) ? this.error : error as String?,
  );
}

const Object _keep = Object();

final transactionsProvider =
    NotifierProvider.autoDispose<TransactionsNotifier, TransactionsState>(
      TransactionsNotifier.new,
    );

class TransactionsNotifier extends AutoDisposeNotifier<TransactionsState> {
  @override
  TransactionsState build() {
    ref.watch(
      sessionControllerProvider.select((session) => session.isAuthenticated),
    );
    unawaited(Future<void>.microtask(refresh));
    return const TransactionsState();
  }

  Future<void> refresh() async {
    state = state.copyWith(loading: true, error: null);
    try {
      final page = await ref.read(walletRepositoryProvider).transactions();
      state = TransactionsState(
        items: page.items,
        meta: page.meta,
        loading: false,
      );
    } on CustomerApiException catch (error) {
      state = state.copyWith(loading: false, error: error.message);
    }
  }

  Future<void> loadMore() async {
    if (state.loading || state.loadingMore || !state.hasMore) return;
    state = state.copyWith(loadingMore: true, error: null);
    try {
      final page = await ref
          .read(walletRepositoryProvider)
          .transactions(page: state.meta.currentPage + 1);
      state = state.copyWith(
        items: [...state.items, ...page.items],
        meta: page.meta,
        loadingMore: false,
      );
    } on CustomerApiException catch (error) {
      state = state.copyWith(loadingMore: false, error: error.message);
    }
  }
}

enum PurchasePhase {
  idle,
  creatingOrder,
  awaitingCheckout,
  verifying,
  processing,
  succeeded,
  pending,
  failed,
  cancelled,
  unavailable,
}

@immutable
class PurchaseState {
  const PurchaseState({
    this.phase = PurchasePhase.idle,
    this.message,
    this.coinsAdded,
  });
  final PurchasePhase phase;
  final String? message;
  final int? coinsAdded;

  bool get busy => switch (phase) {
    PurchasePhase.creatingOrder ||
    PurchasePhase.awaitingCheckout ||
    PurchasePhase.verifying ||
    PurchasePhase.processing => true,
    _ => false,
  };
}

@immutable
class PurchaseTimings {
  const PurchaseTimings({
    this.pollInterval = const Duration(seconds: 2),
    this.maxPolls = 10,
  });
  final Duration pollInterval;
  final int maxPolls;
}

final purchaseTimingsProvider = Provider<PurchaseTimings>(
  (ref) => const PurchaseTimings(),
);

final purchaseControllerProvider =
    NotifierProvider<PurchaseController, PurchaseState>(PurchaseController.new);

class PurchaseController extends Notifier<PurchaseState> {
  StreamSubscription<RazorpayEvent>? _events;
  final Map<int, String> _idempotencyKeys = {};
  static String get _pendingMessage =>
      'Your payment is still being confirmed. Coins are added automatically once it completes.';
  PurchaseOrder? _order;
  int? _packageId;
  CheckoutPayload? _checkout;
  bool _disposed = false;

  @override
  PurchaseState build() {
    _disposed = false;
    final gateway = ref.watch(razorpayGatewayProvider);
    _events = gateway.events.listen(_onGatewayEvent);
    ref.onDispose(() {
      _disposed = true;
      _events?.cancel();
    });
    return const PurchaseState();
  }

  /// Clears a finished result so the UI can start fresh.
  void acknowledge() {
    if (!state.busy) state = const PurchaseState();
  }

  Future<void> buy(CoinPackage package) async {
    if (state.busy) return;
    state = const PurchaseState(phase: PurchasePhase.creatingOrder);
    _packageId = package.id;
    if (!ref.read(razorpayCheckoutEnabledProvider)) {
      // Compile-time lock: never reach the server or Checkout.
      _clearOrder();
      state = PurchaseState(
        phase: PurchasePhase.unavailable,
        message: EnglishText.instance.t('wallet.purchases_not_in_app.message'),
      );
      return;
    }
    final key = _idempotencyKeys.putIfAbsent(package.id, uuidV4);
    try {
      String? externalToken;
      final payments = ref.read(walletProvider).valueOrNull?.payments;
      final platform = payments?.platform ?? clientPlatformName();
      if (platform == 'android') {
        // TODO(billing): Play Billing products are not set up yet, so only the
        // alternative (external transaction token) branch can proceed.
        final choice = await ref
            .read(alternativeBillingProvider)
            .chooseBilling(package);
        if (_disposed) return;
        switch (choice) {
          case AlternativeBillingChosen(:final externalTransactionToken):
            externalToken = externalTransactionToken;
          case PlayBillingChosen() || AlternativeBillingUnavailable():
            _clearOrder();
            state = PurchaseState(
              phase: PurchasePhase.unavailable,
              message: EnglishText.instance.t(
                'wallet.purchases_not_in_app.message',
              ),
            );
            return;
        }
      }
      final created = await ref
          .read(walletRepositoryProvider)
          .createOrder(
            packageId: package.id,
            idempotencyKey: key,
            externalTransactionToken: externalToken,
          );
      if (_disposed) return;
      final replayed =
          created.order.status == PurchaseStatus.paid ||
          created.order.status == PurchaseStatus.processing;
      if (replayed ||
          created.checkout.key.isEmpty ||
          created.checkout.orderId.isEmpty) {
        // The server replayed an order that is already settled or being
        // settled (checkout is null then). Opening Checkout would fail, so
        // re-read the wallet and tell the user instead.
        _idempotencyKeys.remove(package.id);
        _clearOrder();
        await ref.read(walletProvider.notifier).refresh();
        if (_disposed) return;
        state = PurchaseState(
          phase: PurchasePhase.pending,
          message: _pendingMessage,
        );
        return;
      }
      _order = created.order;
      _checkout = created.checkout;
      state = const PurchaseState(phase: PurchasePhase.awaitingCheckout);
      ref
          .read(razorpayGatewayProvider)
          .open(created.checkout.toCheckoutOptions());
    } on CustomerApiException catch (error) {
      if (_disposed) return;
      _clearOrder();
      final unavailable = error.isUnavailable || error.isForbidden;
      state = PurchaseState(
        phase: unavailable ? PurchasePhase.unavailable : PurchasePhase.failed,
        message: error.isForbidden && isPlatformBlockedReason(error.reason)
            ? EnglishText.instance.t('wallet.purchases_not_in_app.message')
            : error.message,
      );
    }
  }

  void _onGatewayEvent(RazorpayEvent event) {
    final order = _order;
    if (order == null || state.phase != PurchasePhase.awaitingCheckout) return;
    switch (event) {
      case RazorpaySuccess():
        unawaited(_verify(order, event));
      case RazorpayFailure():
        unawaited(_recordFailure(order, event));
      case RazorpayExternalWallet():
        unawaited(_recordExternalWallet(order, event));
    }
  }

  Future<void> _verify(PurchaseOrder order, RazorpaySuccess event) async {
    state = const PurchaseState(phase: PurchasePhase.verifying);
    final repository = ref.read(walletRepositoryProvider);
    try {
      final result = await repository.verify(
        orderId: order.id,
        razorpayOrderId: event.orderId ?? _checkout?.orderId ?? '',
        razorpayPaymentId: event.paymentId ?? '',
        razorpaySignature: event.signature ?? '',
      );
      if (_disposed) return;
      switch (result.order.status) {
        case PurchaseStatus.paid:
          await _succeed(order, result.balance);
        case PurchaseStatus.processing:
          await _pollUntilSettled(order);
        default:
          _fail('Your payment could not be confirmed. Please try again.');
      }
    } on CustomerApiException catch (error) {
      if (_disposed) return;
      if (error.statusCode == 422 || error.statusCode == 404) {
        _idempotencyKeys.remove(_packageId);
        _fail(error.message);
      } else {
        // The payment may have been captured even though verification did not
        // complete (offline, timeout). The webhook can still credit the
        // coins, so poll the order instead of reporting a failure.
        await _pollUntilSettled(order);
      }
    }
  }

  Future<void> _pollUntilSettled(PurchaseOrder order) async {
    state = PurchaseState(
      phase: PurchasePhase.processing,
      message: 'Confirming your payment…',
    );
    final timings = ref.read(purchaseTimingsProvider);
    final repository = ref.read(walletRepositoryProvider);
    for (var attempt = 0; attempt < timings.maxPolls; attempt++) {
      await Future<void>.delayed(timings.pollInterval);
      if (_disposed) return;
      try {
        final latest = await repository.order(order.id);
        if (_disposed) return;
        if (latest.status == PurchaseStatus.paid) {
          await _succeed(order, null);
          return;
        }
        if (latest.status == PurchaseStatus.failed) {
          _fail(latest.failureReason ?? 'The payment was not completed.');
          return;
        }
      } on CustomerApiException {
        // Keep polling; transient errors should not abandon a paid order.
      }
    }
    if (_disposed) return;
    _idempotencyKeys.remove(_packageId);
    _clearOrder();
    state = PurchaseState(
      phase: PurchasePhase.pending,
      message: _pendingMessage,
    );
    unawaited(ref.read(walletProvider.notifier).refresh());
  }

  Future<void> _succeed(PurchaseOrder order, int? balance) async {
    final notifier = ref.read(walletProvider.notifier);
    if (balance != null) {
      notifier.applyBalance(balance);
    } else {
      await notifier.refresh();
    }
    if (_disposed) return;
    _idempotencyKeys.remove(_packageId);
    _clearOrder();
    if (ref.exists(transactionsProvider)) ref.invalidate(transactionsProvider);
    state = PurchaseState(
      phase: PurchasePhase.succeeded,
      coinsAdded: order.coins,
      message: EnglishText.instance.t('wallet.purchase.coins_added', {
        'coins': order.coins,
      }),
    );
  }

  Future<void> _recordFailure(
    PurchaseOrder order,
    RazorpayFailure event,
  ) async {
    await _reportFailure(
      order,
      reason: event.cancelled ? 'cancelled' : 'failed',
      code: event.code?.toString(),
      description: event.message,
    );
    if (_disposed) return;
    // Only a dismissal before paying keeps the key (the same order is reused
    // on retry); any other result must not replay this order.
    if (!event.cancelled) _idempotencyKeys.remove(_packageId);
    _clearOrder();
    state = event.cancelled
        ? PurchaseState(
            phase: PurchasePhase.cancelled,
            message: 'Payment cancelled. You have not been charged.',
          )
        : PurchaseState(
            phase: PurchasePhase.failed,
            message: (event.message?.isNotEmpty ?? false)
                ? event.message
                : 'The payment did not go through. Please try again.',
          );
  }

  Future<void> _recordExternalWallet(
    PurchaseOrder order,
    RazorpayExternalWallet event,
  ) async {
    await _reportFailure(
      order,
      reason: 'failed',
      code: 'EXTERNAL_WALLET',
      description: 'External wallet selected: ${event.walletName ?? 'unknown'}',
    );
    if (_disposed) return;
    _idempotencyKeys.remove(_packageId);
    _clearOrder();
    state = PurchaseState(
      phase: PurchasePhase.failed,
      message:
          'That wallet is not supported inside LUVZY. Choose card, UPI or net banking instead.',
    );
  }

  Future<void> _reportFailure(
    PurchaseOrder order, {
    required String reason,
    String? code,
    String? description,
  }) async {
    try {
      await ref
          .read(walletRepositoryProvider)
          .reportFailure(
            orderId: order.id,
            reason: reason,
            code: code,
            description: description,
          );
    } on CustomerApiException {
      // Recording the dismissal is best effort; the order stays retryable.
    }
  }

  void _fail(String message) {
    _idempotencyKeys.remove(_packageId);
    _clearOrder();
    state = PurchaseState(phase: PurchasePhase.failed, message: message);
  }

  void _clearOrder() {
    _order = null;
    _checkout = null;
  }
}
