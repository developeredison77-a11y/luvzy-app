import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/interaction.dart';
import '../../../domain/entities/member_profile.dart';

sealed class MemberProfileState extends Equatable {
  const MemberProfileState();

  @override
  List<Object?> get props => [];
}

final class MemberProfileInitial extends MemberProfileState {
  const MemberProfileInitial();
}

final class MemberProfileLoading extends MemberProfileState {
  const MemberProfileLoading();
}

final class MemberProfileFailure extends MemberProfileState {
  const MemberProfileFailure(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

/// The profile is on screen. [liked], [interested] and [following] are the
/// viewer's state as reported by the server, or locally toggled when an older
/// server omits follow state. [pending] are the requests in flight.
final class MemberProfileLoaded extends MemberProfileState {
  const MemberProfileLoaded({
    required this.member,
    required this.liked,
    required this.interested,
    required this.following,
    required this.viewerIsGirl,
    this.pending = const {},
  });

  final MemberProfile member;
  final bool liked;
  final bool interested;
  final bool following;
  final bool viewerIsGirl;
  final Set<InteractionType> pending;

  @override
  List<Object?> get props => [
    member,
    liked,
    interested,
    following,
    viewerIsGirl,
    pending,
  ];
}

enum MemberProfileNoticeKind {
  liked,
  unliked,
  interestSent,
  interestWithdrawn,
  followed,
  unfollowed,
}

/// An action went through (shown once as a toast).
final class MemberProfileNotice extends MemberProfileLoaded {
  MemberProfileNotice.of(MemberProfileLoaded base, this.kind)
    : super(
        member: base.member,
        liked: base.liked,
        interested: base.interested,
        following: base.following,
        viewerIsGirl: base.viewerIsGirl,
        pending: base.pending,
      );

  final MemberProfileNoticeKind kind;

  @override
  List<Object?> get props => [...super.props, kind];
}

/// An action was refused; the buttons are back where they were.
final class MemberProfileActionFailed extends MemberProfileLoaded {
  MemberProfileActionFailed.of(MemberProfileLoaded base, this.failure)
    : super(
        member: base.member,
        liked: base.liked,
        interested: base.interested,
        following: base.following,
        viewerIsGirl: base.viewerIsGirl,
        pending: base.pending,
      );

  final Failure failure;

  @override
  List<Object?> get props => [...super.props, failure];
}
