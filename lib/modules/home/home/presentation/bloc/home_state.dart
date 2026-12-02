import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../discovery/domain/entities/active_profile.dart';
import '../../../../profile/domain/entities/my_profile.dart';

/// What a failed action tried to do.
enum HomeAction { presence, interest }

sealed class HomeState extends Equatable {
  const HomeState();

  @override
  List<Object?> get props => [];
}

final class HomeInitial extends HomeState {
  const HomeInitial();
}

final class HomeLoading extends HomeState {
  const HomeLoading();
}

/// The profile could not be loaded, so the page cannot tell what to show.
final class HomeFailure extends HomeState {
  const HomeFailure(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

/// The page is on screen. [active] is null while the members strip loads
/// (or after it failed, then [activeFailure] says why); [balance] is null
/// while the server's balance is unknown (boys only). [online] is the
/// presence shown, changed at once and reverted if the server refuses.
final class HomeLoaded extends HomeState {
  const HomeLoaded({
    required this.profile,
    required this.online,
    this.active,
    this.activeFailure,
    this.balance,
    this.pendingInterest = const {},
    this.presenceBusy = false,
  });

  final MyProfile profile;
  final bool online;
  final ActiveProfiles? active;
  final Failure? activeFailure;
  final int? balance;

  /// Profile keys whose interest change is on its way to the server.
  final Set<String> pendingInterest;
  final bool presenceBusy;

  @override
  List<Object?> get props => [
    profile,
    online,
    active,
    activeFailure,
    balance,
    pendingInterest,
    presenceBusy,
  ];
}

/// The server accepted an interest change ([interested] is the new state).
final class HomeInterestSet extends HomeLoaded {
  HomeInterestSet({
    required HomeLoaded from,
    required this.name,
    required this.interested,
  }) : super(
         profile: from.profile,
         online: from.online,
         active: from.active,
         activeFailure: from.activeFailure,
         balance: from.balance,
         pendingInterest: from.pendingInterest,
         presenceBusy: from.presenceBusy,
       );

  final String name;
  final bool interested;

  @override
  List<Object?> get props => [...super.props, name, interested];
}

/// The server applied the girl's presence (see [HomeLoaded.online]).
final class HomePresenceSet extends HomeLoaded {
  HomePresenceSet({required HomeLoaded from})
    : super(
        profile: from.profile,
        online: from.online,
        active: from.active,
        activeFailure: from.activeFailure,
        balance: from.balance,
        pendingInterest: from.pendingInterest,
        presenceBusy: from.presenceBusy,
      );
}

/// The server refused [action]; what was shown is back where it was.
final class HomeActionFailed extends HomeLoaded {
  HomeActionFailed({
    required HomeLoaded from,
    required this.action,
    required this.failure,
  }) : super(
         profile: from.profile,
         online: from.online,
         active: from.active,
         activeFailure: from.activeFailure,
         balance: from.balance,
         pendingInterest: from.pendingInterest,
         presenceBusy: from.presenceBusy,
       );

  final HomeAction action;
  final Failure failure;

  @override
  List<Object?> get props => [...super.props, action, failure];
}
