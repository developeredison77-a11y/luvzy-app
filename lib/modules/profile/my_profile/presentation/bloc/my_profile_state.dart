import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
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
    this.presenceBusy = false,
    this.signingOut = false,
  });

  final MyProfile profile;
  final PhotoReview photoReview;
  final bool online;
  final bool presenceBusy;
  final bool signingOut;

  @override
  List<Object?> get props => [
    profile,
    photoReview,
    online,
    presenceBusy,
    signingOut,
  ];
}

/// The server refused a presence change; the switch is back where it was.
final class MyProfilePresenceFailed extends MyProfileLoaded {
  const MyProfilePresenceFailed({
    required this.failure,
    required super.profile,
    required super.photoReview,
    required super.online,
  });

  final Failure failure;

  @override
  List<Object?> get props => [...super.props, failure];
}
