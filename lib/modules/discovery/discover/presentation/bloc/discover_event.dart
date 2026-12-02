import 'dart:async';

import 'package:equatable/equatable.dart';

import '../../../domain/entities/member_profile.dart';

sealed class DiscoverEvent extends Equatable {
  const DiscoverEvent();

  @override
  List<Object?> get props => [];
}

final class DiscoverStarted extends DiscoverEvent {
  const DiscoverStarted();
}

final class DiscoverRetried extends DiscoverEvent {
  const DiscoverRetried();
}

final class DiscoverRefreshRequested extends DiscoverEvent {
  const DiscoverRefreshRequested({this.done});

  final Completer<void>? done;
}

final class DiscoverLoadMoreRequested extends DiscoverEvent {
  const DiscoverLoadMoreRequested();
}

/// "Pass": the member leaves the deck (kept for this visit only).
final class DiscoverPassed extends DiscoverEvent {
  const DiscoverPassed(this.member);

  final MemberProfile member;

  @override
  List<Object?> get props => [member];
}

/// "Like" (boys): saves the member to Likes.
final class DiscoverLiked extends DiscoverEvent {
  const DiscoverLiked(this.member);

  final MemberProfile member;

  @override
  List<Object?> get props => [member];
}

/// "Interest" (girls): sends interest, or withdraws it when already sent.
final class DiscoverInterestToggled extends DiscoverEvent {
  const DiscoverInterestToggled(this.member);

  final MemberProfile member;

  @override
  List<Object?> get props => [member];
}

/// A member was blocked on their profile: drop them from the deck.
final class DiscoverMemberRemoved extends DiscoverEvent {
  const DiscoverMemberRemoved(this.memberId);

  final int memberId;

  @override
  List<Object?> get props => [memberId];
}
