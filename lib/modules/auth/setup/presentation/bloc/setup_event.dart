import 'package:equatable/equatable.dart';

sealed class SetupEvent extends Equatable {
  const SetupEvent();

  @override
  List<Object?> get props => [];
}

/// Save the first-profile details.
final class SetupSubmitted extends SetupEvent {
  const SetupSubmitted({
    required this.dateOfBirth,
    required this.bio,
    required this.interests,
  });

  final DateTime dateOfBirth;
  final String bio;
  final List<String> interests;

  @override
  List<Object?> get props => [dateOfBirth, bio, interests];
}
