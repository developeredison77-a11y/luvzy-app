import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/usecases/get_support_requests.dart';
import '../../../domain/usecases/watch_support_changes.dart';
import 'support_requests_event.dart';
import 'support_requests_state.dart';

/// The member's contact requests (`/contact-us`).
class SupportRequestsBloc
    extends Bloc<SupportRequestsEvent, SupportRequestsState> {
  SupportRequestsBloc({
    required GetSupportRequests getRequests,
    required WatchSupportChanges watchChanges,
  }) : _getRequests = getRequests,
       _watchChanges = watchChanges,
       super(const SupportRequestsInitial()) {
    on<SupportRequestsStarted>(_onStarted);
    on<SupportRequestsRetried>(_onRetried);
    on<SupportRequestsRefreshRequested>(_onRefresh);
    on<SupportRequestsFilterChanged>(_onFilter);
  }

  final GetSupportRequests _getRequests;
  final WatchSupportChanges _watchChanges;
  StreamSubscription<void>? _changes;
  int _generation = 0;

  Future<void> _onStarted(
    SupportRequestsStarted event,
    Emitter<SupportRequestsState> emit,
  ) async {
    await _changes?.cancel();
    _changes = _watchChanges().listen(
      (_) => add(const SupportRequestsRefreshRequested()),
    );
    await _load(emit, showLoading: true);
  }

  Future<void> _onRetried(
    SupportRequestsRetried event,
    Emitter<SupportRequestsState> emit,
  ) => _load(emit, showLoading: true);

  Future<void> _onRefresh(
    SupportRequestsRefreshRequested event,
    Emitter<SupportRequestsState> emit,
  ) async {
    try {
      await _load(emit, showLoading: state is! SupportRequestsLoaded);
    } finally {
      event.done?.complete();
    }
  }

  Future<void> _load(
    Emitter<SupportRequestsState> emit, {
    required bool showLoading,
  }) async {
    final generation = ++_generation;
    if (showLoading) emit(const SupportRequestsLoading());
    try {
      final requests = await _getRequests();
      if (generation != _generation) return;
      final current = state;
      emit(
        SupportRequestsLoaded(
          requests,
          filter: current is SupportRequestsLoaded
              ? current.filter
              : SupportRequestFilter.all,
        ),
      );
    } on Failure catch (failure) {
      if (generation != _generation) return;
      // A failed background refresh keeps the requests on screen.
      if (state is! SupportRequestsLoaded) {
        emit(SupportRequestsFailure(failure));
      }
    }
  }

  void _onFilter(
    SupportRequestsFilterChanged event,
    Emitter<SupportRequestsState> emit,
  ) {
    final current = state;
    if (current is! SupportRequestsLoaded) return;
    emit(SupportRequestsLoaded(current.requests, filter: event.filter));
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    return super.close();
  }
}
