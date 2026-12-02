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

/// One calendar day (`YYYY-MM-DD`, in the Spotlight timezone) and whether
/// it can be booked.
class SpotlightDay extends Equatable {
  const SpotlightDay({required this.date, required this.status});

  final String date;
  final SpotlightDayStatus status;

  bool get bookable => status == SpotlightDayStatus.available;

  @override
  List<Object?> get props => [date, status];
}
