import '../entities/checkout.dart';
import '../repositories/wallet_repository.dart';

/// Sends Razorpay's payment result for the server to verify.
class VerifyCoinOrder {
  const VerifyCoinOrder(this._repository);

  final WalletRepository _repository;

  Future<VerifyResult> call({
    required int orderId,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  }) => _repository.verify(
    orderId: orderId,
    razorpayOrderId: razorpayOrderId,
    razorpayPaymentId: razorpayPaymentId,
    razorpaySignature: razorpaySignature,
  );
}
