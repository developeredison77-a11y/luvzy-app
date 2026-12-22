import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/pagination/paginator.dart';
import '../../../domain/entities/referral_summary.dart';
import '../../../domain/usecases/get_referral_summary.dart';
import '../../../domain/usecases/watch_referral_changes.dart';
import 'referrals_event.dart';
import 'referrals_state.dart';

/// The boy's invite page: his code, link and QR, the server's totals, the
/// paged list of invited friends and the rewards. Follows realtime
/// `referrals` and `wallet`.
class ReferralsBloc extends Bloc<ReferralsEvent, ReferralsState> {
  ReferralsBloc({
    required GetReferralSummary getSummary,
    required WatchReferralChanges watchChanges,
  }) : _getSummary = getSummary,
       _watchChanges = watchChanges,
       super(const ReferralsInitial()) {
    on<ReferralsStarted>(_onStarted);
    on<ReferralsRetried>((event, emit) => _load(emit, showLoading: true));
    on<ReferralsRefreshRequested>(_onRefresh);
    on<ReferralsChanged>(_onChanged);
    on<ReferralsMoreRequested>((event, emit) => _more(emit, retry: false));
    on<ReferralsMoreRetried>((event, emit) => _more(emit, retry: true));
  }

  /// The server's page size.
  static const _perPage = 20;

  final GetReferralSummary _getSummary;
  final WatchReferralChanges _watchChanges;
  StreamSubscription<void>? _changes;
  int _generation = 0;

  ReferralSummary? _summary;
  final Paginator<ReferredFriend, int> _list = Paginator(
    keyOf: (friend) => friend.id,
    perPage: _perPage,
  );

  void _emitLoaded(Emitter<ReferralsState> emit) {
    final summary = _summary;
    if (summary == null || isClosed) return;
    final error = _list.failure;
    emit(
      ReferralsLoaded(
        summary: summary,
        items: _list.items,
        hasMore: _list.hasMore,
        loadingMore: _list.loadingMore,
        moreFailure:
            _list.failureKind == PaginationFailureKind.nextPage &&
                error is Failure
            ? error
            : null,
      ),
    );
  }

  Future<void> _onStarted(
    ReferralsStarted event,
    Emitter<ReferralsState> emit,
  ) async {
    await _changes?.cancel();
    _changes = _watchChanges().listen((_) {
      if (!isClosed) add(const ReferralsChanged());
    });
    await _load(emit, showLoading: true);
  }

  Future<void> _onRefresh(
    ReferralsRefreshRequested event,
    Emitter<ReferralsState> emit,
  ) async {
    try {
      await _load(emit, showLoading: state is! ReferralsLoaded);
    } finally {
      event.done?.complete();
    }
  }

  /// Loads page 1 and starts the list over. The rows on screen stay until the
  /// fresh ones arrive.
  Future<void> _load(
    Emitter<ReferralsState> emit, {
    required bool showLoading,
  }) async {
    final generation = ++_generation;
    if (showLoading) {
      _summary = null;
      emit(const ReferralsLoading());
    }
    try {
      final page = await _getSummary();
      if (generation != _generation || isClosed) return;
      _summary = page;
      _list.applyFirst(_list.reset(), page);
      _emitLoaded(emit);
    } on Failure catch (failure) {
      if (generation != _generation || isClosed) return;
      // A failed background refresh keeps what is on screen.
      if (state is! ReferralsLoaded) emit(ReferralsFailure(failure));
    }
  }

  /// A realtime change: progress of rows already on screen can change too, so
  /// start over from page 1 while the rows stay until the fresh ones arrive.
  Future<void> _onChanged(
    ReferralsChanged event,
    Emitter<ReferralsState> emit,
  ) async {
    if (_summary == null) return;
    await _load(emit, showLoading: false);
  }

  Future<void> _more(
    Emitter<ReferralsState> emit, {
    required bool retry,
  }) async {
    if (_summary == null) return;
    final request = _list.beginNext(retry: retry);
    if (request == null) return;
    _emitLoaded(emit);
    try {
      final page = await _getSummary(page: request.page);
      if (!_list.completeNext(request, page)) return;
    } on Failure catch (failure) {
      if (!_list.failNext(request, failure)) return;
    }
    _emitLoaded(emit);
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    return super.close();
  }
}
