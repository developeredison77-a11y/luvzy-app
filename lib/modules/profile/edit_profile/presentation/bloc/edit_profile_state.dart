import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/validation/validators.dart';
import '../../../domain/entities/my_profile.dart';
import '../../../domain/entities/profile_photo.dart';

sealed class EditProfileState extends Equatable {
  const EditProfileState();

  @override
  List<Object?> get props => [];
}

final class EditProfileInitial extends EditProfileState {
  const EditProfileInitial();
}

final class EditProfileLoading extends EditProfileState {
  const EditProfileLoading();
}

final class EditProfileLoadFailed extends EditProfileState {
  const EditProfileLoadFailed(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

/// The form can be edited. [photoUploading] and [saving] disable the
/// matching buttons; [fieldErrors] are the server's per-field messages from
/// the last refused save.
final class EditProfileReady extends EditProfileState {
  const EditProfileReady({
    required this.profile,
    required this.photo,
    this.photoUploading = false,
    this.saving = false,
    this.fieldErrors = const {},
  });

  final MyProfile profile;
  final ProfilePhotoStatus photo;
  final bool photoUploading;
  final bool saving;
  final Map<String, List<String>> fieldErrors;

  @override
  List<Object?> get props => [
    profile,
    photo,
    photoUploading,
    saving,
    fieldErrors,
  ];
}

/// The form values did not pass the local checks.
final class EditProfileInvalid extends EditProfileReady {
  EditProfileInvalid.of(
    EditProfileReady ready, {
    this.dateOfBirthError,
    this.cityInvalid = false,
    this.announced = false,
  }) : super(
         profile: ready.profile,
         photo: ready.photo,
         photoUploading: ready.photoUploading,
         saving: ready.saving,
         fieldErrors: ready.fieldErrors,
       );

  final DateOfBirthError? dateOfBirthError;
  final bool cityInvalid;

  /// What is left after the member fixed another field: the page already
  /// told them, so it does not toast again.
  final bool announced;

  @override
  List<Object?> get props => [
    ...super.props,
    dateOfBirthError,
    cityInvalid,
    announced,
  ];
}

/// The server refused the save; its field messages are in [fieldErrors].
final class EditProfileSaveFailed extends EditProfileReady {
  EditProfileSaveFailed.of(EditProfileReady ready, this.failure)
    : super(
        profile: ready.profile,
        photo: ready.photo,
        photoUploading: ready.photoUploading,
        saving: ready.saving,
        fieldErrors: ready.fieldErrors,
      );

  final Failure failure;

  @override
  List<Object?> get props => [...super.props, failure];
}

/// The profile was saved; the page goes back to My profile.
final class EditProfileSaved extends EditProfileState {
  const EditProfileSaved();
}

/// A photo was uploaded; [review] says whether it is live or waits for
/// review.
final class EditProfilePhotoUploaded extends EditProfileReady {
  EditProfilePhotoUploaded.of(EditProfileReady ready, this.review)
    : super(
        profile: ready.profile,
        photo: ready.photo,
        photoUploading: ready.photoUploading,
        saving: ready.saving,
        fieldErrors: ready.fieldErrors,
      );

  final PhotoReview review;

  @override
  List<Object?> get props => [...super.props, review];
}

/// The photo could not be uploaded: [failure] from the server, or null when
/// the local check refused it: a type the server does not list
/// ([unsupportedType]) or a size over [limit] bytes.
final class EditProfilePhotoFailed extends EditProfileReady {
  EditProfilePhotoFailed.of(
    EditProfileReady ready, {
    this.failure,
    this.limit,
    this.unsupportedType = false,
  }) : super(
         profile: ready.profile,
         photo: ready.photo,
         photoUploading: ready.photoUploading,
         saving: ready.saving,
         fieldErrors: ready.fieldErrors,
       );

  final Failure? failure;

  /// The server's photo size limit in bytes, for the too-large message.
  final int? limit;

  /// The photo's type is not one the server accepts.
  final bool unsupportedType;

  bool get tooLarge => failure == null && !unsupportedType;

  @override
  List<Object?> get props => [...super.props, failure, limit, unsupportedType];
}
