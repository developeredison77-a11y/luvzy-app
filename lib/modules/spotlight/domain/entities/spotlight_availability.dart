import 'package:equatable/equatable.dart';

enum SpotlightDayStatus {
  available,
  reserved,
  blocked,
  past,
  outsideWindow,

  /// A status this app version does not know (not bookable).
  other,
}

/// Who holds a reserved day, as the server names them.
class SpotlightBooker extends Equatable {
  const SpotlightBooker({required this.name, required this.isYou});

  final String name;
  final bool isYou;

  @override
  List<Object?> get props => [name, isYou];
}

/// One calendar day (`YYYY-MM-DD`, in the Spotlight timezone) and whether
/// it can be booked.
class SpotlightDay extends Equatable {
  const SpotlightDay({required this.date, required this.status, this.bookedBy});

  final String date;
  final SpotlightDayStatus status;

  /// Who booked a reserved day; null when the server did not say.
  final SpotlightBooker? bookedBy;

  bool get bookable => status == SpotlightDayStatus.available;

  @override
  List<Object?> get props => [date, status, bookedBy];
}
