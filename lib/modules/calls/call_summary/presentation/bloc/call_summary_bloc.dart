import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/api/session_signal.dart';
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
    List<Duration> pollDelays = defaultPollDelays,
  }) : _getCall = getCall,
       _pollDelays = pollDelays,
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

  /// Pauses between the server checks while it still reports the call as
  /// running after the client ended it (about 70 s in all, past the server's
  /// 60 s heartbeat_stale, when it settles a call the client lost).
  static const defaultPollDelays = [
    Duration(seconds: 1),
    Duration(seconds: 2),
    Duration(seconds: 3),
    Duration(seconds: 5),
    Duration(seconds: 8),
    Duration(seconds: 13),
    Duration(seconds: 18),
    Duration(seconds: 20),
  ];

  final List<Duration> _pollDelays;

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
    var shownSnapshot = false;
    for (var attempt = 0; ; attempt++) {
      var retry = !event.call.status.isTerminal;
      try {
        final fresh = await _getCall(event.call.id);
        if (generation != _generation || emit.isDone) return;
        if (state is! CallSummaryRefreshing && state is! CallSummaryReady) {
          return;
        }
        if (fresh.status.isTerminal) {
          emit(CallSummaryReady(call: fresh, reason: event.reason));
          return;
        }
        // The server has not settled a call the client ended on its own
        // (lost connection, timeout): keep asking until it does.
        retry = true;
      } on Failure catch (failure) {
        if (generation != _generation || emit.isDone) return;
        // The snapshot stays; without the server's word no rating is offered.
        if (!_isTransient(failure)) retry = false;
      }
      if (!retry || attempt >= _pollDelays.length) {
        if (!shownSnapshot) {
          emit(CallSummaryReady(call: event.call, reason: event.reason));
        }
        return;
      }
      if (!shownSnapshot) {
        // Show the local numbers now; the server's replace them in place.
        shownSnapshot = true;
        emit(CallSummaryReady(call: event.call, reason: event.reason));
      }
      await Future<void>.delayed(_pollDelays[attempt]);
      if (generation != _generation || emit.isDone) return;
      if (state is! CallSummaryReady) return;
    }
  }

  /// A failure that another try may fix (no network, timeout, server trouble).
  static bool _isTransient(Failure failure) => switch (failure.kind) {
    FailureKind.network ||
    FailureKind.timeout ||
    FailureKind.rateLimited ||
    FailureKind.unavailable ||
    FailureKind.server ||
    FailureKind.badResponse ||
    FailureKind.unknown => true,
    _ => false,
  };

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
  /// another try. A 403 `terms_acceptance_required` also keeps the form: the
  /// terms prompt opens, and the member can send the rating once accepted.
  CallSummaryShown _afterFailure(CallSummaryReady from, Failure failure) {
    final needsTerms = failure.code == TermsAcceptanceRequired.codeName;
    if (!needsTerms &&
        (failure.kind == FailureKind.conflict ||
            failure.kind == FailureKind.forbidden)) {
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
