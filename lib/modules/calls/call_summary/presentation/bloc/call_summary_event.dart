import 'package:equatable/equatable.dart';

import '../../../domain/entities/call_outcomes.dart';
import '../../../domain/entities/call_record.dart';

sealed class CallSummaryEvent extends Equatable {
  const CallSummaryEvent();

  @override
  List<Object?> get props => [];
}

/// An answered call is over: show its summary. [call] is the last snapshot;
/// the bloc asks the server for the final one. [reason] is null after a local
/// hang-up.
final class CallSummaryOpened extends CallSummaryEvent {
  const CallSummaryOpened(this.call, this.reason);

  final CallRecord call;
  final CallEndReason? reason;

  @override
  List<Object?> get props => [call, reason];
}

/// The caller tapped a star (1-5).
final class CallSummaryStarsChosen extends CallSummaryEvent {
  const CallSummaryStarsChosen(this.stars);

  final int stars;

  @override
  List<Object?> get props => [stars];
}

/// The caller sent the rating with an optional [comment].
final class CallSummaryRatingSubmitted extends CallSummaryEvent {
  const CallSummaryRatingSubmitted(this.comment);

  final String comment;

  @override
  List<Object?> get props => [comment];
}

/// The caller skipped rating.
final class CallSummarySkipRequested extends CallSummaryEvent {
  const CallSummarySkipRequested();
}

/// Another call started while the summary showed: drop the summary.
final class CallSummaryDismissed extends CallSummaryEvent {
  const CallSummaryDismissed();
}
