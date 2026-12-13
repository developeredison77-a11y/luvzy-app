import 'dart:async';

import 'package:equatable/equatable.dart';

sealed class SpotlightEvent extends Equatable {
  const SpotlightEvent();

  @override
  List<Object?> get props => [];
}

/// The page opened: load the rules, calendar and bookings, follow live
/// updates.
final class SpotlightStarted extends SpotlightEvent {
  const SpotlightStarted();
}

final class SpotlightRetried extends SpotlightEvent {
  const SpotlightRetried();
}

/// Pull to refresh or a live change; the chosen dates stay.
final class SpotlightRefreshRequested extends SpotlightEvent {
  const SpotlightRefreshRequested({this.done});

  final Completer<void>? done;
}

/// A calendar day (`YYYY-MM-DD`) was tapped: select it or unselect it.
final class SpotlightDateToggled extends SpotlightEvent {
  const SpotlightDateToggled(this.date);

  final String date;

  @override
  List<Object?> get props => [date];
}

final class SpotlightDateRemoved extends SpotlightEvent {
  const SpotlightDateRemoved(this.date);

  final String date;

  @override
  List<Object?> get props => [date];
}

/// A quick plan was tapped: choose the earliest [days] free days in a row.
final class SpotlightPlanPicked extends SpotlightEvent {
  const SpotlightPlanPicked(this.days);

  final int days;

  @override
  List<Object?> get props => [days];
}

final class SpotlightDatesCleared extends SpotlightEvent {
  const SpotlightDatesCleared();
}

/// The member confirmed the booking of the chosen dates.
final class SpotlightBookRequested extends SpotlightEvent {
  const SpotlightBookRequested();
}
