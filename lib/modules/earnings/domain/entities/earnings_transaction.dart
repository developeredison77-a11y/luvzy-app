import 'package:equatable/equatable.dart';

/// One earning (or adjustment) of the host.
class EarningsTransaction extends Equatable {
  const EarningsTransaction({
    required this.id,
    required this.type,
    required this.amountPaise,
    this.date,
    this.reference,
  });

  final String id;

  /// `audio`, `video`, `call`, `chat`, `gift` or `adjustment`.
  final String type;

  /// Signed paise, as the server sent it.
  final int amountPaise;
  final DateTime? date;
  final String? reference;

  bool get isCredit => amountPaise >= 0;

  @override
  List<Object?> get props => [id, type, amountPaise, date, reference];
}
