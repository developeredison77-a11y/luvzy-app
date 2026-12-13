import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/call_outcomes.dart';
import '../../../domain/entities/call_record.dart';

/// How the rating part of the summary ended.
enum CallSummaryOutcome {
  /// The rating was saved.
  rated,

  /// The caller skipped.
  skipped,

  /// The server says the call was already rated or skipped, the rating
  /// window passed, or rating is not available for it.
  alreadyDone,
}

sealed class CallSummaryState extends Equatable {
  const CallSummaryState();

  @override
  List<Object?> get props => [];
}

/// No summary is showing.
final class CallSummaryHidden extends CallSummaryState {
  const CallSummaryHidden();
}

/// A summary is showing for [call].
sealed class CallSummaryShown extends CallSummaryState {
  const CallSummaryShown({required this.call, required this.reason});

  final CallRecord call;
  final CallEndReason? reason;

  /// The server says the caller may still rate this call.
  bool get canRate => call.rating?.canRate ?? false;

  @override
  List<Object?> get props => [call, reason];
}

/// The last snapshot shows while the final call is fetched.
final class CallSummaryRefreshing extends CallSummaryShown {
  const CallSummaryRefreshing({required super.call, required super.reason});
}

/// The final call is in (or could not be fetched; then the snapshot stays).
/// [stars] is what the caller picked so far (0 = nothing). [failure] is the
/// last refused rating or skip.
final class CallSummaryReady extends CallSummaryShown {
  const CallSummaryReady({
    required super.call,
    required super.reason,
    this.stars = 0,
    this.failure,
  });

  final int stars;
  final Failure? failure;

  @override
  List<Object?> get props => [call, reason, stars, failure];
}

/// A rating or a skip is on its way.
final class CallSummarySubmitting extends CallSummaryShown {
  const CallSummarySubmitting({
    required super.call,
    required super.reason,
    required this.stars,
    required this.skipping,
  });

  final int stars;
  final bool skipping;

  @override
  List<Object?> get props => [call, reason, stars, skipping];
}

/// The rating part is done; the screen closes.
final class CallSummaryFinished extends CallSummaryShown {
  const CallSummaryFinished({
    required super.call,
    required super.reason,
    required this.outcome,
  });

  final CallSummaryOutcome outcome;

  @override
  List<Object?> get props => [call, reason, outcome];
}
