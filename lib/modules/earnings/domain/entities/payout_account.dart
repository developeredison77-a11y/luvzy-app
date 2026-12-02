import 'package:equatable/equatable.dart';

/// The host's bank account. The server keeps the number encrypted and only
/// ever sends [maskedNumber]; the app never stores or logs a full number.
class PayoutAccount extends Equatable {
  const PayoutAccount({
    required this.id,
    required this.bankName,
    required this.holderName,
    required this.maskedNumber,
    required this.ifsc,
    required this.verificationStatus,
  });

  final int id;
  final String bankName;
  final String holderName;
  final String maskedNumber;
  final String ifsc;

  /// `verified`, `rejected` or `pending`.
  final String verificationStatus;

  bool get verified => verificationStatus == 'verified';

  @override
  List<Object?> get props => [
    id,
    bankName,
    holderName,
    maskedNumber,
    ifsc,
    verificationStatus,
  ];
}
