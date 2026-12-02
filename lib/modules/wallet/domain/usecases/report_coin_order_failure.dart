import '../repositories/wallet_repository.dart';

/// Tells the server a payment was dismissed or failed in Checkout.
class ReportCoinOrderFailure {
  const ReportCoinOrderFailure(this._repository);

  final WalletRepository _repository;

  Future<void> call({
    required int orderId,
    required String reason,
    String? code,
    String? description,
    String? razorpayPaymentId,
  }) => _repository.reportFailure(
    orderId: orderId,
    reason: reason,
    code: code,
    description: description,
    razorpayPaymentId: razorpayPaymentId,
  );
}
