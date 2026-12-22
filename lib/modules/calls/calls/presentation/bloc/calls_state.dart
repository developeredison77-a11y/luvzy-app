import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/call_record.dart';

/// One part of the page that loads on its own.
sealed class CallsSection<T> extends Equatable {
  const CallsSection();

  @override
  List<Object?> get props => [];
}

final class CallsSectionLoading<T> extends CallsSection<T> {
  const CallsSectionLoading();
}

final class CallsSectionReady<T> extends CallsSection<T> {
  const CallsSectionReady(this.value);

  final T value;

  @override
  List<Object?> get props => [value];
}

final class CallsSectionFailed<T> extends CallsSection<T> {
  const CallsSectionFailed(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

/// Whether calling is switched on on the server.
enum CallsAvailability { checking, available, unavailable }

/// A swipe-to-remove the server refused; shown once.
class CallHideFailure extends Equatable {
  const CallHideFailure({required this.failure, required this.serial});

  final Failure failure;

  /// Distinguishes two equal refusals in a row.
  final int serial;

  @override
  List<Object?> get props => [failure, serial];
}

/// A "Clear history" the server refused; shown once.
class CallClearFailure extends Equatable {
  const CallClearFailure({required this.failure, required this.serial});

  final Failure failure;

  /// Distinguishes two equal refusals in a row.
  final int serial;

  @override
  List<Object?> get props => [failure, serial];
}

sealed class CallsState extends Equatable {
  const CallsState();

  @override
  List<Object?> get props => [];
}

final class CallsInitial extends CallsState {
  const CallsInitial();
}

/// The page with its sections.
final class CallsLoaded extends CallsState {
  const CallsLoaded({
    required this.receivesCalls,
    required this.availability,
    required this.history,
    this.historyHasMore = false,
    this.historyLoadingMore = false,
    this.historyMoreFailure,
    this.hiding = const {},
    this.restores = const {},
    this.hideFailure,
    this.hiddenCount = 0,
    this.clearing = false,
    this.clearedCount = 0,
    this.clearFailure,
  });

  /// Girl accounts receive calls and do not place them.
  final bool receivesCalls;
  final CallsAvailability availability;

  /// The loaded part of the log, newest first.
  final CallsSection<List<CallRecord>> history;

  /// The server has more pages after the loaded ones.
  final bool historyHasMore;

  /// The next page is being fetched.
  final bool historyLoadingMore;

  /// Why the next page failed; auto-load pauses until a retry.
  final Failure? historyMoreFailure;

  /// Calls swiped away whose removal the server has not settled yet.
  final Set<int> hiding;

  /// How often each call came back after a refused removal (gives its row a
  /// fresh identity).
  final Map<int, int> restores;
  final CallHideFailure? hideFailure;

  /// How many removals the server confirmed (each one shows a toast).
  final int hiddenCount;

  /// "Clear history" is waiting for the server.
  final bool clearing;

  /// How many history clears the server confirmed (each one shows a toast).
  final int clearedCount;
  final CallClearFailure? clearFailure;

  bool get callsUnavailable => availability == CallsAvailability.unavailable;

  /// The log without the calls being removed.
  List<CallRecord> get visibleHistory => switch (history) {
    CallsSectionReady(:final value) =>
      value.where((call) => !hiding.contains(call.id)).toList(),
    _ => const [],
  };

  @override
  List<Object?> get props => [
    receivesCalls,
    availability,
    history,
    historyHasMore,
    historyLoadingMore,
    historyMoreFailure,
    hiding,
    restores,
    hideFailure,
    hiddenCount,
    clearing,
    clearedCount,
    clearFailure,
  ];
}
