import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/usecases/get_call.dart';
import '../../../domain/usecases/rate_call.dart';
import '../../../domain/usecases/skip_call_rating.dart';
import 'call_summary_event.dart';
import 'call_summary_state.dart';

/// The summary after an answered call: the final call from the server (talk
/// time, coins, rating state) and, for the caller, the rating. Every number
/// is the server's.
class CallSummaryBloc extends Bloc<CallSummaryEvent, CallSummaryState> {
  CallSummaryBloc({
    required GetCall getCall,
    required RateCall rateCall,
    required SkipCallRating skipRating,
  }) : _getCall = getCall,
       _rateCall = rateCall,
       _skipRating = skipRating,
       super(const CallSummaryHidden()) {
    on<CallSummaryOpened>(_onOpened);
    on<CallSummaryStarsChosen>(_onStars);
    on<CallSummaryRatingSubmitted>(_onSubmitted);
    on<CallSummarySkipRequested>(_onSkip);
    on<CallSummaryDismissed>(_onDismissed);
  }

  static const _maxStars = 5;

  /// Bumped when a summary opens or is dismissed; an answer that arrives for
  /// an older summary is dropped.
  int _generation = 0;

  final GetCall _getCall;
  final RateCall _rateCall;
  final SkipCallRating _skipRating;

  Future<void> _onOpened(
    CallSummaryOpened event,
    Emitter<CallSummaryState> emit,
  ) async {
    final generation = ++_generation;
    emit(CallSummaryRefreshing(call: event.call, reason: event.reason));
    try {
      final fresh = await _getCall(event.call.id);
      if (generation != _generation) return;
      emit(CallSummaryReady(call: fresh, reason: event.reason));
    } on Failure {
      if (generation != _generation) return;
      // The snapshot stays; without the server's word no rating is offered.
      emit(CallSummaryReady(call: event.call, reason: event.reason));
    }
  }

  void _onDismissed(
    CallSummaryDismissed event,
    Emitter<CallSummaryState> emit,
  ) {
    _generation++;
    emit(const CallSummaryHidden());
  }

  void _onStars(CallSummaryStarsChosen event, Emitter<CallSummaryState> emit) {
    final current = state;
    if (current is! CallSummaryReady ||
        !current.canRate ||
        event.stars < 1 ||
        event.stars > _maxStars) {
      return;
    }
    emit(
      CallSummaryReady(
        call: current.call,
        reason: current.reason,
        stars: event.stars,
      ),
    );
  }

  Future<void> _onSubmitted(
    CallSummaryRatingSubmitted event,
    Emitter<CallSummaryState> emit,
  ) async {
    final current = state;
    if (current is! CallSummaryReady || !current.canRate || current.stars < 1) {
      return;
    }
    final generation = _generation;
    emit(
      CallSummarySubmitting(
        call: current.call,
        reason: current.reason,
        stars: current.stars,
        skipping: false,
      ),
    );
    try {
      await _rateCall(
        current.call.id,
        stars: current.stars,
        comment: event.comment.trim(),
      );
      if (generation != _generation) return;
      emit(
        CallSummaryFinished(
          call: current.call,
          reason: current.reason,
          outcome: CallSummaryOutcome.rated,
        ),
      );
    } on Failure catch (failure) {
      if (generation != _generation) return;
      emit(_afterFailure(current, failure));
    }
  }

  Future<void> _onSkip(
    CallSummarySkipRequested event,
    Emitter<CallSummaryState> emit,
  ) async {
    final current = state;
    if (current is! CallSummaryReady || !current.canRate) return;
    final generation = _generation;
    emit(
      CallSummarySubmitting(
        call: current.call,
        reason: current.reason,
        stars: current.stars,
        skipping: true,
      ),
    );
    try {
      await _skipRating(current.call.id);
      if (generation != _generation) return;
      emit(
        CallSummaryFinished(
          call: current.call,
          reason: current.reason,
          outcome: CallSummaryOutcome.skipped,
        ),
      );
    } on Failure catch (failure) {
      if (generation != _generation) return;
      emit(_afterFailure(current, failure));
    }
  }

  /// 409 (already rated or skipped, or the rating window passed) and 403
  /// (rating not available, for example after a block): nothing is left to
  /// ask, so close quietly. Anything else keeps the form (and the stars) for
  /// another try.
  CallSummaryShown _afterFailure(CallSummaryReady from, Failure failure) {
    if (failure.kind == FailureKind.conflict ||
        failure.kind == FailureKind.forbidden) {
      return CallSummaryFinished(
        call: from.call,
        reason: from.reason,
        outcome: CallSummaryOutcome.alreadyDone,
      );
    }
    return CallSummaryReady(
      call: from.call,
      reason: from.reason,
      stars: from.stars,
      failure: failure,
    );
  }
}
