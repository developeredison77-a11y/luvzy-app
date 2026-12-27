import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/media/megabytes.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../../../shared/widgets/unsaved_changes_guard.dart';
import '../../../my_profile/presentation/widgets/my_profile_placeholders.dart';
import '../../../domain/entities/profile_photo.dart';
import '../../../domain/entities/profile_update.dart';
import '../bloc/edit_profile_bloc.dart';
import '../bloc/edit_profile_event.dart';
import '../bloc/edit_profile_state.dart';
import '../widgets/date_of_birth_field.dart';
import '../widgets/interest_labels.dart';
import '../widgets/photo_picker.dart';

/// Edit profile. [pickPhoto] chooses the photo (the gallery by default).
class EditProfilePage extends StatelessWidget {
  const EditProfilePage({this.pickPhoto = pickPhotoFromGallery, super.key});

  final PhotoPicker pickPhoto;

  void _onState(BuildContext context, EditProfileState state) {
    final l10n = appText;
    switch (state) {
      case EditProfileSaved():
        AppToast.success(context, l10n.profileEditUpdated);
        context.go(AppRoutes.myProfile);
      case EditProfileInvalid(announced: true):
        break;
      case EditProfileInvalid(:final dateOfBirthError, :final cityInvalid):
        // Other invalid fields show their message inline: nothing to toast.
        final message = dateOfBirthError != null
            ? l10n.dateOfBirthError(dateOfBirthError)
            : cityInvalid
            ? l10n.profileEditCityInvalid
            : null;
        if (message != null) AppToast.error(context, message);
      case EditProfileSaveFailed(:final failure, :final fieldErrors):
        if (fieldErrors.isEmpty) {
          AppToast.error(context, l10n.failureMessage(failure));
        }
      case EditProfilePhotoUploaded(:final review):
        AppToast.success(
          context,
          review == PhotoReview.pending
              ? l10n.profilePhotoSubmitted
              : l10n.profilePhotoUpdated,
        );
      case EditProfilePhotoFailed(
        :final failure,
        :final limit,
        :final unsupportedType,
        :final photo,
      ):
        AppToast.error(
          context,
          failure != null
              ? failure.fieldErrors['profile_image']?.first ??
                    l10n.failureMessage(failure)
              : unsupportedType
              ? l10n.profilePhotoUnsupportedType(
                  photo.uploadLimits.imageFormatLabel,
                )
              : limit != null
              ? l10n.profilePhotoTooLarge(megabytes(limit))
              : l10n.errorsValidation,
        );
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return BlocConsumer<EditProfileBloc, EditProfileState>(
      listenWhen: (previous, current) =>
          current is EditProfileSaved ||
          current is EditProfileInvalid ||
          current is EditProfileSaveFailed ||
          current is EditProfilePhotoUploaded ||
          current is EditProfilePhotoFailed,
      listener: _onState,
      // Saved navigates away: keep the form (save button busy) meanwhile.
      buildWhen: (previous, current) => current is! EditProfileSaved,
      builder: (context, state) => PageScroll(
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () async {
                if (!await Navigator.maybePop(context) && context.mounted) {
                  context.go(AppRoutes.myProfile);
                }
              },
              icon: const Icon(Icons.arrow_back),
              label: Text(l10n.commonNavMyProfile),
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                foregroundColor: AppColors.of(context).textMuted,
              ),
            ),
          ),
          PageHeading(
            eyebrow: l10n.profileEditEyebrow,
            title: l10n.profileEditTitle,
            subtitle: l10n.profileEditSubtitle,
          ),
          ...switch (state) {
            EditProfileInitial() || EditProfileLoading() => [
              PageSkeleton(
                child: _EditForm(
                  state: EditProfileReady(
                    profile: MyProfilePlaceholders.loaded(girl: false).profile,
                    photo: const ProfilePhotoStatus(),
                  ),
                  pickPhoto: pickPhoto,
                ),
              ),
            ],
            EditProfileLoadFailed(:final failure) => [
              PageFailure(
                title: l10n.profileMyProfileUnavailable,
                failure: failure,
                onRetry: () => context.read<EditProfileBloc>().add(
                  const EditProfileRetried(),
                ),
              ),
            ],
            EditProfileSaved() => const [SizedBox.shrink()],
            EditProfileReady() => [
              _EditForm(
                key: const ValueKey('edit-profile-form'),
                state: state,
                pickPhoto: pickPhoto,
              ),
            ],
          },
        ],
      ),
    );
  }
}

class _EditForm extends StatefulWidget {
  const _EditForm({required this.state, required this.pickPhoto, super.key});

  final EditProfileReady state;
  final PhotoPicker pickPhoto;

  @override
  State<_EditForm> createState() => _EditFormState();
}

class _EditFormState extends State<_EditForm> {
  late final TextEditingController _city;
  late final TextEditingController _occupation;
  late final TextEditingController _bio;
  late final Set<String> _interests;
  late DateTime? _dateOfBirth;

  @override
  void initState() {
    super.initState();
    final profile = widget.state.profile;
    _city = TextEditingController(text: profile.city);
    _occupation = TextEditingController(text: profile.occupation);
    _bio = TextEditingController(text: profile.bio);
    _interests = {...profile.interests};
    _dateOfBirth = profile.dateOfBirth;
  }

  @override
  void dispose() {
    _city.dispose();
    _occupation.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _changePhoto() async {
    final bloc = context.read<EditProfileBloc>();
    final file = await widget.pickPhoto();
    if (file != null) bloc.add(EditProfilePhotoPicked(file));
  }

  void _save() => context.read<EditProfileBloc>().add(
    EditProfileSubmitted(
      dateOfBirth: _dateOfBirth,
      city: _city.text,
      bio: _bio.text,
      occupation: _occupation.text,
      interests: [
        for (final value in {...ProfileInterests.values, ..._interests})
          if (_interests.contains(value)) value,
      ],
    ),
  );

  bool get _dirty {
    final profile = widget.state.profile;
    return _city.text != profile.city ||
        _occupation.text != profile.occupation ||
        _bio.text != profile.bio ||
        _dateOfBirth != profile.dateOfBirth ||
        !(_interests.length == profile.interests.toSet().length &&
            _interests.containsAll(profile.interests));
  }

  void _edited(String field) =>
      context.read<EditProfileBloc>().add(EditProfileFieldEdited(field));

  String? _fieldError(String key) => widget.state.fieldErrors[key]?.firstOrNull;

  String _photoText(AppText l10n, ProfilePhotoStatus photo) =>
      switch (photo.review) {
        PhotoReview.pending => l10n.profileEditPhotoPending,
        PhotoReview.rejected =>
          photo.reason == null
              ? l10n.profileEditPhotoRejected
              : l10n.profileEditPhotoRejectedReason(photo.reason!),
        PhotoReview.approved => l10n.profileEditPhotoApproved,
        PhotoReview.none => l10n.profileEditPhotoAdd,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final state = widget.state;
    final profile = state.profile;
    final photo = state.photo;
    final busy = state.saving;
    final dobError = switch (state) {
      EditProfileInvalid(:final dateOfBirthError?) => l10n.dateOfBirthError(
        dateOfBirthError,
      ),
      _ => _fieldError('date_of_birth'),
    };
    final cityError = switch (state) {
      EditProfileInvalid(cityInvalid: true) => l10n.profileEditCityInvalid,
      _ => _fieldError('city'),
    };
    final choices = [
      ...ProfileInterests.values,
      for (final value in _interests)
        if (!ProfileInterests.values.contains(value)) value,
    ];
    final form = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          child: Row(
            children: [
              MemberAvatar(
                name: profile.name,
                photoUrl: photo.photoUrl ?? profile.photoUrl,
                size: 56,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.profileEditPhotoTitle,
                      style: Styles.quicksand14Bold,
                    ),
                    Text(
                      _photoText(l10n, photo),
                      style: Styles.quicksand11.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: state.photoUploading ? null : _changePhoto,
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                child: Text(
                  state.photoUploading
                      ? l10n.profileEditUploading
                      : l10n.profileEditPhotoChange,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        TextFormField(
          initialValue: profile.name,
          readOnly: true,
          decoration: InputDecoration(
            labelText: l10n.profileEditNameLabel,
            helperText: l10n.profileEditNameHelp,
            helperMaxLines: 2,
          ),
        ),
        const SizedBox(height: 11),
        DateOfBirthField(
          value: _dateOfBirth,
          errorText: dobError,
          enabled: !busy,
          onChanged: (value) {
            setState(() => _dateOfBirth = value);
            _edited('date_of_birth');
          },
        ),
        const SizedBox(height: 11),
        TextFormField(
          controller: _city,
          enabled: !busy,
          onChanged: (_) => _edited('city'),
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: l10n.profileEditCityLabel,
            errorText: cityError,
          ),
        ),
        const SizedBox(height: 11),
        TextFormField(
          controller: _occupation,
          enabled: !busy,
          onChanged: (_) => _edited('occupation'),
          textCapitalization: TextCapitalization.sentences,
          maxLength: 160,
          decoration: InputDecoration(
            labelText: l10n.profileEditOccupationLabel,
            counterText: '',
            errorText: _fieldError('occupation'),
          ),
        ),
        const SizedBox(height: 11),
        TextFormField(
          controller: _bio,
          enabled: !busy,
          onChanged: (_) => _edited('bio'),
          maxLength: 500,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: l10n.profileEditIntroLabel,
            errorText: _fieldError('bio'),
          ),
        ),
        const SizedBox(height: 12),
        Text(l10n.profileEditInterests, style: Styles.quicksand14Bold),
        const SizedBox(height: 8),
        Wrap(
          spacing: 7,
          runSpacing: 5,
          children: [
            for (final item in choices)
              FilterChip(
                label: Text(interestLabel(l10n, item)),
                selected: _interests.contains(item),
                selectedColor: Palette.purple.withValues(alpha: .35),
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onSelected: busy
                    ? null
                    : (value) {
                        setState(
                          () => value
                              ? _interests.add(item)
                              : _interests.remove(item),
                        );
                        _edited('interests');
                      },
              ),
          ],
        ),
        if (_fieldError('interests') case final error?)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              error,
              style: Styles.quicksand12.copyWith(color: Palette.danger),
            ),
          ),
        const SizedBox(height: 22),
        GradientButton(
          label: busy ? l10n.commonSaving : l10n.profileEditSave,
          icon: Icons.check,
          busy: busy,
          onPressed: busy ? null : _save,
        ),
      ],
    );
    // Typing rebuilds the guard (the text controllers notify); the photo
    // never counts as unsaved (it uploads straight away).
    return ListenableBuilder(
      listenable: Listenable.merge([_city, _occupation, _bio]),
      builder: (context, _) => UnsavedChangesGuard(
        dirty: _dirty && !busy,
        onDiscard: () =>
            context.canPop() ? context.pop() : context.go(AppRoutes.myProfile),
        child: form,
      ),
    );
  }
}
