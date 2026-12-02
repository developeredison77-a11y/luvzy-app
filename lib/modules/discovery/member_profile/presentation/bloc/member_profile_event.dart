import 'dart:async';

import 'package:equatable/equatable.dart';

sealed class MemberProfileEvent extends Equatable {
  const MemberProfileEvent();

  @override
  List<Object?> get props => [];
}

final class MemberProfileStarted extends MemberProfileEvent {
  const MemberProfileStarted();
}

final class MemberProfileRetried extends MemberProfileEvent {
  const MemberProfileRetried();
}

final class MemberProfileRefreshRequested extends MemberProfileEvent {
  const MemberProfileRefreshRequested({this.done});

  final Completer<void>? done;
}

/// Like or unlike (boys' action on a profile).
final class MemberProfileLikeToggled extends MemberProfileEvent {
  const MemberProfileLikeToggled();
}

/// Send or withdraw interest (girls' action on a profile).
final class MemberProfileInterestToggled extends MemberProfileEvent {
  const MemberProfileInterestToggled();
}

final class MemberProfileFollowToggled extends MemberProfileEvent {
  const MemberProfileFollowToggled();
}
