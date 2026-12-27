import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../ratings/domain/entities/host_rating.dart';
import '../../../domain/entities/my_profile.dart';
import '../../../domain/entities/profile_photo.dart';

sealed class MyProfileState extends Equatable {
  const MyProfileState();

  @override
  List<Object?> get props => [];
}

final class MyProfileInitial extends MyProfileState {
  const MyProfileInitial();
}

final class MyProfileLoading extends MyProfileState {
  const MyProfileLoading();
}

final class MyProfileFailure extends MyProfileState {
  const MyProfileFailure(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

/// The profile is on screen. [online] is the presence shown (changed
/// immediately, reverted if the server refuses).
final class MyProfileLoaded extends MyProfileState {
  const MyProfileLoaded({
    required this.profile,
    required this.photoReview,
    required this.online,
    this.ratings,
    this.presenceBusy = false,
    this.signingOut = false,
    this.presenceLocked = false,
  });

  final MyProfile profile;
  final PhotoReview photoReview;
  final bool online;

  /// The host's rating totals from the server; null for members who are not
  /// hosts or while they could not be loaded.
  final RatingsSummary? ratings;
  final bool presenceBusy;
  final bool signingOut;

  /// A host in a call cannot change her status; the switch is disabled.
  final bool presenceLocked;

  @override
  List<Object?> get props => [
    profile,
    photoReview,
    online,
    ratings,
    presenceBusy,
    signingOut,
    presenceLocked,
  ];
}

/// The server applied a presence change (shown once as a toast).
final class MyProfilePresenceSaved extends MyProfileLoaded {
  const MyProfilePresenceSaved({
    required super.profile,
    required super.photoReview,
    required super.online,
    super.ratings,
    super.presenceLocked,
  });
}

/// The server refused a presence change; the switch is back where it was.
final class MyProfilePresenceFailed extends MyProfileLoaded {
  const MyProfilePresenceFailed({
    required this.failure,
    required super.profile,
    required super.photoReview,
    required super.online,
    super.ratings,
    super.presenceLocked,
  });

  final Failure failure;

  @override
  List<Object?> get props => [...super.props, failure];
}

/// Sign out was refused because a call is in progress (shown once as a
/// toast); the call keeps running.
final class MyProfileSignOutRefused extends MyProfileLoaded {
  const MyProfileSignOutRefused({
    required super.profile,
    required super.photoReview,
    required super.online,
    super.ratings,
    super.presenceLocked,
  });
}
