import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../discovery/domain/entities/active_profile.dart';
import '../../../../discovery/domain/entities/received_like.dart';
import '../../../../profile/domain/entities/my_profile.dart';
import '../../../../wallet/domain/entities/play_checkout.dart';
import '../../../domain/entities/home_promo.dart';
import '../../../domain/entities/home_spotlight.dart';

/// One independent part of the page: still loading, loaded, or failed (its
/// first load). Each section fails on its own.
sealed class HomeSection<T> extends Equatable {
  const HomeSection();

  @override
  List<Object?> get props => [];
}

final class HomeSectionLoading<T> extends HomeSection<T> {
  const HomeSectionLoading();
}

final class HomeSectionReady<T> extends HomeSection<T> {
  const HomeSectionReady(this.value);

  final T value;

  @override
  List<Object?> get props => [value];
}

final class HomeSectionFailed<T> extends HomeSection<T> {
  const HomeSectionFailed(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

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

/// The page is on screen; every section is loading, loaded or failed on its
/// own. [pendingLikes] holds the profile keys whose like or interest change
/// is on its way to the server. [featuredInterested] is null until the
/// girl's interest in today's featured member is known.
final class HomeLoaded extends HomeState {
  const HomeLoaded({
    required this.profile,
    required this.active,
    required this.likes,
    required this.promo,
    required this.spotlight,
    this.pendingLikes = const {},
    this.featuredInterested,
    this.featuredInterestBusy = false,
    this.play,
  });

  final MyProfile profile;
  final HomeSection<ActiveProfiles> active;
  final HomeSection<ReceivedLikesPage> likes;
  final HomeSection<HomePromo> promo;
  final HomeSection<HomeSpotlight> spotlight;
  final Set<String> pendingLikes;
  final bool? featuredInterested;
  final bool featuredInterestBusy;

  /// Set when the promo's coin packs are sold through Google Play.
  final PlayCheckout? play;

  @override
  List<Object?> get props => [
    profile,
    active,
    likes,
    promo,
    spotlight,
    pendingLikes,
    featuredInterested,
    featuredInterestBusy,
    play,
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
         active: from.active,
         likes: from.likes,
         promo: from.promo,
         spotlight: from.spotlight,
         pendingLikes: from.pendingLikes,
         featuredInterested: from.featuredInterested,
         featuredInterestBusy: from.featuredInterestBusy,
         play: from.play,
       );

  final String name;
  final bool interested;

  @override
  List<Object?> get props => [...super.props, name, interested];
}

/// The server refused a like or interest change; what was shown is back
/// where it was.
final class HomeActionFailed extends HomeLoaded {
  HomeActionFailed({required HomeLoaded from, required this.failure})
    : super(
        profile: from.profile,
        active: from.active,
        likes: from.likes,
        promo: from.promo,
        spotlight: from.spotlight,
        pendingLikes: from.pendingLikes,
        featuredInterested: from.featuredInterested,
        featuredInterestBusy: from.featuredInterestBusy,
        play: from.play,
      );

  final Failure failure;

  @override
  List<Object?> get props => [...super.props, failure];
}
