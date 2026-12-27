import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/validation/validators.dart';
import '../../../domain/entities/my_profile.dart';
import '../../../domain/entities/profile_photo.dart';
import '../../../domain/entities/profile_update.dart';
import '../../../domain/usecases/get_my_profile.dart';
import '../../../domain/usecases/get_profile_photo_status.dart';
import '../../../domain/usecases/update_my_profile.dart';
import '../../../domain/usecases/upload_profile_photo.dart';
import 'edit_profile_event.dart';
import 'edit_profile_state.dart';

/// Edit profile: name (read only), date of birth, city, occupation,
/// introduction, interests and the profile photo with its review state.
class EditProfileBloc extends Bloc<EditProfileEvent, EditProfileState> {
  EditProfileBloc({
    required GetMyProfile getMyProfile,
    required GetProfilePhotoStatus getPhotoStatus,
    required UpdateMyProfile updateMyProfile,
    required UploadProfilePhoto uploadPhoto,
  }) : _getMyProfile = getMyProfile,
       _getPhotoStatus = getPhotoStatus,
       _updateMyProfile = updateMyProfile,
       _uploadPhoto = uploadPhoto,
       super(const EditProfileInitial()) {
    on<EditProfileStarted>((event, emit) => _load(emit));
    on<EditProfileRetried>((event, emit) => _load(emit));
    on<EditProfileSubmitted>(_onSubmitted);
    on<EditProfilePhotoPicked>(_onPhotoPicked);
    on<EditProfileFieldEdited>(_onFieldEdited);
  }

  final GetMyProfile _getMyProfile;
  final GetProfilePhotoStatus _getPhotoStatus;
  final UpdateMyProfile _updateMyProfile;
  final UploadProfilePhoto _uploadPhoto;

  MyProfile? _profile;
  ProfilePhotoStatus _photo = const ProfilePhotoStatus();
  bool _uploading = false;
  bool _saving = false;
  Map<String, List<String>> _fieldErrors = const {};

  EditProfileReady? _ready() {
    final profile = _profile;
    if (profile == null) return null;
    return EditProfileReady(
      profile: profile,
      photo: _photo,
      photoUploading: _uploading,
      saving: _saving,
      fieldErrors: _fieldErrors,
    );
  }

  Future<void> _load(Emitter<EditProfileState> emit) async {
    emit(const EditProfileLoading());
    try {
      _profile = await _getMyProfile();
      try {
        _photo = await _getPhotoStatus();
      } on Failure {
        _photo = const ProfilePhotoStatus();
      }
      emit(_ready()!);
    } on Failure catch (failure) {
      emit(EditProfileLoadFailed(failure));
    }
  }

  Future<void> _onSubmitted(
    EditProfileSubmitted event,
    Emitter<EditProfileState> emit,
  ) async {
    final ready = _ready();
    if (ready == null || _saving) return;
    final city = event.city.trim();
    final dateOfBirth = event.dateOfBirth;
    final dobError = validateAdultDate(dateOfBirth);
    final cityInvalid =
        city.length < 2 || !RegExp(r'\p{L}', unicode: true).hasMatch(city);
    if (dobError != null || dateOfBirth == null || cityInvalid) {
      emit(
        EditProfileInvalid.of(
          ready,
          dateOfBirthError: dobError,
          cityInvalid: cityInvalid,
        ),
      );
      return;
    }
    _saving = true;
    _fieldErrors = const {};
    emit(_ready()!);
    try {
      await _updateMyProfile(
        ProfileUpdate(
          dateOfBirth: dateOfBirth,
          city: city,
          bio: event.bio,
          occupation: event.occupation,
          interests: event.interests,
        ),
      );
      _saving = false;
      emit(const EditProfileSaved());
    } on Failure catch (failure) {
      _saving = false;
      _fieldErrors = failure.fieldErrors;
      emit(EditProfileSaveFailed.of(_ready()!, failure));
    }
  }

  /// Drops the edited field's message (the server's or the local check's) and
  /// keeps every other field's.
  void _onFieldEdited(
    EditProfileFieldEdited event,
    Emitter<EditProfileState> emit,
  ) {
    final current = state;
    if (current is! EditProfileReady) return;
    final field = event.field;
    final hadServerError = _fieldErrors.containsKey(field);
    final invalid = current is EditProfileInvalid ? current : null;
    final dobError = field == 'date_of_birth'
        ? null
        : invalid?.dateOfBirthError;
    final cityInvalid = field != 'city' && (invalid?.cityInvalid ?? false);
    final hadLocalError =
        invalid != null &&
        (dobError != invalid.dateOfBirthError ||
            cityInvalid != invalid.cityInvalid);
    if (!hadServerError && !hadLocalError) return;
    _fieldErrors = Map.of(_fieldErrors)..remove(field);
    if (invalid != null && (dobError != null || cityInvalid)) {
      emit(
        EditProfileInvalid.of(
          _ready()!,
          dateOfBirthError: dobError,
          cityInvalid: cityInvalid,
          announced: true,
        ),
      );
    } else {
      emit(_ready()!);
    }
  }

  Future<void> _onPhotoPicked(
    EditProfilePhotoPicked event,
    Emitter<EditProfileState> emit,
  ) async {
    final ready = _ready();
    if (ready == null || _uploading) return;
    final limits = _photo.uploadLimits;
    final extension = event.file.extension;
    if (extension.isNotEmpty && !limits.allowsImageExtension(extension)) {
      emit(EditProfilePhotoFailed.of(ready, unsupportedType: true));
      return;
    }
    if (event.file.exceeds(limits.maxImageBytes)) {
      emit(EditProfilePhotoFailed.of(ready, limit: limits.maxImageBytes));
      return;
    }
    _uploading = true;
    emit(_ready()!);
    try {
      final review = await _uploadPhoto(event.file);
      var status = ProfilePhotoStatus(
        review: review,
        photoUrl: _photo.photoUrl,
        uploadLimits: _photo.uploadLimits,
      );
      try {
        final fresh = await _getPhotoStatus();
        status = ProfilePhotoStatus(
          review: review,
          reason: fresh.reason,
          photoUrl: fresh.photoUrl,
          uploadLimits: fresh.uploadLimits,
        );
      } on Failure {
        // The upload itself succeeded; show the outcome without the refresh.
      }
      _photo = status;
      _uploading = false;
      await _reloadProfile();
      emit(EditProfilePhotoUploaded.of(_ready()!, review));
    } on Failure catch (failure) {
      _uploading = false;
      emit(EditProfilePhotoFailed.of(_ready()!, failure: failure));
    }
  }

  /// Picks up the new photo address (a photo that needed no review is live
  /// at once). The form keeps working when this fails.
  Future<void> _reloadProfile() async {
    try {
      _profile = await _getMyProfile(refresh: true);
    } on Failure {
      // Keep the profile that is on screen.
    }
  }
}
