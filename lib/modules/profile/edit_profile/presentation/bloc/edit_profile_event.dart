import 'package:equatable/equatable.dart';

import '../../../domain/entities/profile_photo.dart';

sealed class EditProfileEvent extends Equatable {
  const EditProfileEvent();

  @override
  List<Object?> get props => [];
}

/// The page opened: load the current profile and its photo state.
final class EditProfileStarted extends EditProfileEvent {
  const EditProfileStarted();
}

final class EditProfileRetried extends EditProfileEvent {
  const EditProfileRetried();
}

/// Save was pressed with the form's values.
final class EditProfileSubmitted extends EditProfileEvent {
  const EditProfileSubmitted({
    required this.dateOfBirth,
    required this.city,
    required this.bio,
    required this.occupation,
    required this.interests,
  });

  final DateTime? dateOfBirth;
  final String city;
  final String bio;
  final String occupation;
  final List<String> interests;

  @override
  List<Object?> get props => [dateOfBirth, city, bio, occupation, interests];
}

/// The member changed one form field: its error message goes away. [field]
/// is the server's field name (`date_of_birth`, `city`, `occupation`, `bio`,
/// `interests`).
final class EditProfileFieldEdited extends EditProfileEvent {
  const EditProfileFieldEdited(this.field);

  final String field;

  @override
  List<Object?> get props => [field];
}

/// A photo was picked on the device.
final class EditProfilePhotoPicked extends EditProfileEvent {
  const EditProfilePhotoPicked(this.file);

  final ProfilePhotoFile file;

  @override
  List<Object?> get props => [file];
}
