import 'package:equatable/equatable.dart';

/// One earning (or adjustment) of the host.
class EarningsTransaction extends Equatable {
  const EarningsTransaction({
    required this.id,
    required this.type,
    required this.amountPaise,
    this.date,
    this.reference,
    this.minutes,
    this.earnedPaise,
    this.reducedPaise,
    this.durationSeconds,
  });

  final String id;

  /// `audio`, `video`, `call`, `chat`, `gift` or `adjustment`.
  final String type;

  /// Signed paise, as the server sent it.
  final int amountPaise;
  final DateTime? date;
  final String? reference;

  /// Set on a per-call row: the minutes billed, what they earned and the
  /// short-call reduction (all paise), and the call length. Null on other
  /// rows and on the older one-row-per-minute response.
  final int? minutes;
  final int? earnedPaise;
  final int? reducedPaise;
  final int? durationSeconds;

  bool get isCredit => amountPaise >= 0;

  @override
  List<Object?> get props => [
    id,
    type,
    amountPaise,
    date,
    reference,
    minutes,
    earnedPaise,
    reducedPaise,
    durationSeconds,
  ];
}
