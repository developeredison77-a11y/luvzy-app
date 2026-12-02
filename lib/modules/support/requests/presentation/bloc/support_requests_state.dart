import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/support_request.dart';

enum SupportRequestFilter { all, open, resolved }

sealed class SupportRequestsState extends Equatable {
  const SupportRequestsState();

  @override
  List<Object?> get props => [];
}

final class SupportRequestsInitial extends SupportRequestsState {
  const SupportRequestsInitial();
}

final class SupportRequestsLoading extends SupportRequestsState {
  const SupportRequestsLoading();
}

final class SupportRequestsFailure extends SupportRequestsState {
  const SupportRequestsFailure(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

final class SupportRequestsLoaded extends SupportRequestsState {
  const SupportRequestsLoaded(
    this.requests, {
    this.filter = SupportRequestFilter.all,
  });

  final List<SupportRequestSummary> requests;
  final SupportRequestFilter filter;

  int count(SupportRequestFilter filter) =>
      requests.where((item) => _keeps(filter, item)).length;

  List<SupportRequestSummary> get shown => [
    for (final item in requests)
      if (_keeps(filter, item)) item,
  ];

  static bool _keeps(SupportRequestFilter filter, SupportRequestSummary item) =>
      switch (filter) {
        SupportRequestFilter.all => true,
        SupportRequestFilter.open => !item.isResolved,
        SupportRequestFilter.resolved => item.isResolved,
      };

  @override
  List<Object?> get props => [requests, filter];
}
