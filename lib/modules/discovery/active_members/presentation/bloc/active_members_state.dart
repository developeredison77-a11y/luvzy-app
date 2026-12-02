import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/active_profile.dart';

sealed class ActiveMembersState extends Equatable {
  const ActiveMembersState();

  @override
  List<Object?> get props => [];
}

final class ActiveMembersInitial extends ActiveMembersState {
  const ActiveMembersInitial();
}

final class ActiveMembersLoading extends ActiveMembersState {
  const ActiveMembersLoading();
}

final class ActiveMembersFailure extends ActiveMembersState {
  const ActiveMembersFailure(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

/// Members online now. [pending] are the profile keys with an interest
/// request in flight.
final class ActiveMembersLoaded extends ActiveMembersState {
  const ActiveMembersLoaded({
    required this.profiles,
    required this.online,
    this.pending = const {},
  });

  final List<ActiveProfile> profiles;
  final int online;
  final Set<String> pending;

  @override
  List<Object?> get props => [profiles, online, pending];
}

/// Interest was sent or withdrawn (shown once as a toast).
final class ActiveMembersInterestSet extends ActiveMembersLoaded {
  const ActiveMembersInterestSet({
    required this.name,
    required this.interested,
    required super.profiles,
    required super.online,
    super.pending,
  });

  final String name;
  final bool interested;

  @override
  List<Object?> get props => [...super.props, name, interested];
}

/// The interest request was refused; the button is back where it was.
final class ActiveMembersActionFailed extends ActiveMembersLoaded {
  const ActiveMembersActionFailed({
    required this.failure,
    required super.profiles,
    required super.online,
    super.pending,
  });

  final Failure failure;

  @override
  List<Object?> get props => [...super.props, failure];
}
