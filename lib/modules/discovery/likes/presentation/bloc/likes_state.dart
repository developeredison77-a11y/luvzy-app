import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/received_like.dart';

sealed class LikesState extends Equatable {
  const LikesState({this.query = ''});

  final String query;

  @override
  List<Object?> get props => [query];
}

final class LikesInitial extends LikesState {
  const LikesInitial();
}

final class LikesLoading extends LikesState {
  const LikesLoading({super.query});
}

final class LikesFailure extends LikesState {
  const LikesFailure({required this.failure, super.query});

  final Failure failure;

  @override
  List<Object?> get props => [...super.props, failure];
}

/// Members who liked the viewer or showed interest, for [query].
/// [loadFailure] is why the next page (or a reload of the same search)
/// failed; the list stays on screen and auto-load pauses until the retry.
final class LikesLoaded extends LikesState {
  const LikesLoaded({
    required this.items,
    required this.total,
    required this.hasMore,
    super.query,
    this.loadingMore = false,
    this.loadFailure,
  });

  final List<ReceivedLike> items;
  final int total;
  final bool hasMore;
  final bool loadingMore;
  final Failure? loadFailure;

  @override
  List<Object?> get props => [
    ...super.props,
    items,
    total,
    hasMore,
    loadingMore,
    loadFailure,
  ];
}
