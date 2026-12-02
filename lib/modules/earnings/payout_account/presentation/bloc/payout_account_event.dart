import 'package:equatable/equatable.dart';

sealed class PayoutAccountEvent extends Equatable {
  const PayoutAccountEvent();

  @override
  List<Object?> get props => [];
}

/// The page opened: read the saved (masked) account.
final class PayoutAccountStarted extends PayoutAccountEvent {
  const PayoutAccountStarted();
}

final class PayoutAccountRetried extends PayoutAccountEvent {
  const PayoutAccountRetried();
}

/// The member saved the form. The account number goes to the server only:
/// it is left out of [props], so it never shows in an event's equality or
/// description.
final class PayoutAccountSubmitted extends PayoutAccountEvent {
  const PayoutAccountSubmitted({
    required this.holderName,
    required this.bankName,
    required this.accountNumber,
    required this.ifsc,
  });

  final String holderName;
  final String bankName;
  final String accountNumber;
  final String ifsc;

  @override
  List<Object?> get props => [holderName, bankName, ifsc];
}
