import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/constants/app_tokens.dart';
import '../../../../core/text/english_text.dart';
import '../../../../core/network/customer_api.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../calls/presentation/widgets/peer_avatar.dart';
import '../../../safety/presentation/widgets/delete_account_dialog.dart';
import '../../../session/session_controller.dart';
import '../../data/profile_models.dart';
import '../../domain/entities/demo_state.dart';
import '../state/demo_controller.dart';
import '../state/profile_providers.dart';
import '../widgets/date_of_birth_field.dart';

/// Interests offered when editing a profile.
const profileInterestChoices = [
  'Travel',
  'Coffee',
  'Music',
  'Art',
  'Food',
  'Books',
  'Fitness',
];

/// Picks a profile photo and uploads it for review. Shows the server's
/// message (approved or pending review) or the reason it was refused.
Future<void> pickAndUploadProfilePhoto(
  BuildContext context,
  WidgetRef ref,
) async {
  final messenger = ScaffoldMessenger.of(context);
  void say(String message) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 2048,
    maxHeight: 2048,
    imageQuality: 88,
  );
  if (file == null) return;
  if (await file.length() > 5 * 1024 * 1024) {
    say('Choose a photo under 5 MB.');
    return;
  }
  try {
    final upload = await ApiUpload.file(
      field: 'profile_image',
      path: file.path,
      filename: file.name,
    );
    final review = await ref.read(profilePhotoProvider.notifier).upload(upload);
    say(
      review == PhotoReview.pending
          ? 'Photo submitted. It will appear once it has been reviewed.'
          : 'Profile photo updated.',
    );
  } on CustomerApiException catch (error) {
    say(error.fieldErrors['profile_image']?.first ?? error.message);
  }
}

class MyProfileScreen extends ConsumerWidget {
  const MyProfileScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final demo = ref.watch(demoControllerProvider);
    final controller = ref.read(demoControllerProvider.notifier);
    final profileAsync = ref.watch(myProfileProvider);
    final profile = profileAsync.valueOrNull;
    final photo = ref.watch(profilePhotoProvider).valueOrNull;
    final l10n = EnglishText.instance;
    final name = profile?.name.isNotEmpty == true ? profile!.name : demo.name;
    final city = profile?.city.isNotEmpty == true ? profile!.city : demo.city;
    final age = profile?.age;
    final details = [
      if (age != null) l10n.t('profile.my_profile.age', {'count': age}),
      if (city.isNotEmpty) city,
    ].join(' · ');
    return PageScroll(
      children: [
        PageHeading(
          eyebrow: 'Your own space',
          title: 'My profile',
          subtitle: 'How other members see you.',
        ),
        if (profileAsync.hasError && profile == null) ...[
          StateNote(
            icon: Icons.lock_outline,
            title: 'Profile unavailable',
            message: profileAsync.error is CustomerApiException
                ? (profileAsync.error! as CustomerApiException).message
                : 'Your profile could not be loaded. Check your connection and retry.',
          ),
          const SizedBox(height: 8),
          OutlineButton(
            label: 'Retry',
            icon: Icons.refresh,
            onPressed: () => ref.read(myProfileProvider.notifier).reload(),
          ),
          const SizedBox(height: 14),
        ],
        AppCard(
          gradient: const LinearGradient(
            colors: [Color(0xFF372064), Color(0xFF1B1C38)],
          ),
          child: Row(
            children: [
              PeerAvatar(name: name, photoUrl: profile?.photo, size: 62),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 19,
                      ),
                    ),
                    if (details.isNotEmpty)
                      Text(
                        details,
                        style: const TextStyle(color: AppTokens.muted),
                      ),
                    Text(
                      eyebrowCase(
                        context,
                        demo.role == DemoRole.girl
                            ? 'Girl account'
                            : 'Boy account',
                      ),
                      style: TextStyle(
                        color: AppTokens.violet,
                        fontSize: 9,
                        letterSpacing: eyebrowLetterSpacing(context, 1.1),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (photo?.review == PhotoReview.pending)
                      Text(
                        'Photo under review',
                        style: const TextStyle(
                          color: AppTokens.gold,
                          fontSize: 10,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => context.go(AppRoutes.editProfile),
                icon: const Icon(Icons.edit_outlined),
                tooltip: 'Edit profile',
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Eyebrow('A little about you'),
              const SizedBox(height: 7),
              if (profile != null && profile.occupation.isNotEmpty) ...[
                Text(
                  profile.occupation,
                  style: const TextStyle(color: AppTokens.muted),
                ),
                const SizedBox(height: 4),
              ],
              Text(
                profile == null || profile.bio.isEmpty
                    ? 'Tell people what makes you, you.'
                    : profile.bio,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                children: (profile?.interests ?? const <String>[])
                    .map(
                      (interest) => Chip(
                        label: Text(interest),
                        side: const BorderSide(color: AppTokens.line),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 15),
        _ProfileLink(
          icon: Icons.favorite_border,
          title: 'Liked you',
          subtitle: 'People who liked you or showed interest',
          onTap: () => context.go(AppRoutes.likes),
        ),
        _ProfileLink(
          icon: Icons.favorite,
          title: 'Matches',
          subtitle: 'Mutual connections and people you liked',
          onTap: () => context.go(AppRoutes.matches),
        ),
        _ProfileLink(
          icon: Icons.settings_outlined,
          title: 'Settings',
          subtitle: 'Preferences and availability',
          onTap: () => context.go(AppRoutes.settings),
        ),
        _ProfileLink(
          icon: Icons.shield_outlined,
          title: 'Safety center',
          subtitle: 'Privacy, reporting and blocking',
          onTap: () => context.go(AppRoutes.safety),
        ),
        _ProfileLink(
          icon: Icons.help_outline,
          title: 'Help & FAQ',
          subtitle: 'Answers to common questions',
          onTap: () => context.go(AppRoutes.help),
        ),
        const SizedBox(height: 13),
        OutlineButton(
          label: 'Sign out',
          icon: Icons.logout,
          onPressed: () async {
            final yes = await showConfirmDialog(
              context,
              title: 'Sign out of LUVZY?',
              message:
                  'Sign in again with your mobile number and a verification code.',
              confirm: 'Sign out',
            );
            if (yes == true) {
              try {
                await ref.read(customerApiProvider).logout();
              } on CustomerApiException catch (error) {
                if (context.mounted) showLocalMessage(context, error.message);
              }
              ref.read(sessionControllerProvider.notifier).markSignedOut();
              ref.invalidate(notificationInboxProvider);
              if (context.mounted) context.go(AppRoutes.welcome);
            }
          },
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () async {
            final yes = await showConfirmDialog(
              context,
              title: 'Delete local data?',
              message:
                  'This clears the preferences stored on this device, such as your settings and read notifications. You stay signed in and your LUVZY account is not changed. It cannot be undone.',
              confirm: 'Delete data',
            );
            if (yes == true) {
              // Keep the signed-in account's own fields (role, name, city).
              final account = demo;
              await controller.clearLocalData();
              controller.syncAccount(
                role: account.role,
                name: account.name,
                city: account.city,
              );
              if (context.mounted) {
                showLocalMessage(context, 'Local data was deleted.');
              }
            }
          },
          icon: const Icon(Icons.delete_outline),
          label: Text('Delete local data'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppTokens.danger,
            side: const BorderSide(color: AppTokens.danger),
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () async {
            final message = await showDeleteAccountDialog(context);
            if (message == null) return;
            await ref
                .read(sessionControllerProvider.notifier)
                .markAccountClosed(message);
            ref.invalidate(notificationInboxProvider);
            if (context.mounted) context.go(AppRoutes.welcome);
          },
          icon: const Icon(Icons.person_remove_outlined),
          label: Text('Delete account'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppTokens.danger,
            side: const BorderSide(color: AppTokens.danger),
          ),
        ),
        const SizedBox(height: 12),
        StateNote(
          icon: Icons.lock_outline,
          title: 'Your account',
          message:
              'Your profile is stored on your LUVZY account. New profile photos are reviewed before other members can see them.',
        ),
      ],
    );
  }
}

class EditProfileScreen extends ConsumerWidget {
  const EditProfileScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(myProfileProvider);
    final profile = profileAsync.valueOrNull;
    if (profile != null) return _EditProfileForm(profile: profile);
    return PageScroll(
      children: [
        TextButton.icon(
          onPressed: () => context.go(AppRoutes.profile),
          icon: const Icon(Icons.arrow_back),
          label: Text('My profile'),
          style: TextButton.styleFrom(
            alignment: AlignmentDirectional.centerStart,
            foregroundColor: AppTokens.muted,
          ),
        ),
        PageHeading(
          eyebrow: 'Personal details',
          title: 'Edit profile',
          subtitle: 'Tell people a little about yourself.',
        ),
        if (profileAsync.hasError) ...[
          StateNote(
            icon: Icons.lock_outline,
            title: 'Profile unavailable',
            message: profileAsync.error is CustomerApiException
                ? (profileAsync.error! as CustomerApiException).message
                : 'Your profile could not be loaded. Check your connection and retry.',
          ),
          const SizedBox(height: 8),
          OutlineButton(
            label: 'Retry',
            icon: Icons.refresh,
            onPressed: () => ref.invalidate(myProfileProvider),
          ),
        ] else
          const LoadingSkeleton(height: 260, radius: 22),
      ],
    );
  }
}

class _EditProfileForm extends ConsumerStatefulWidget {
  const _EditProfileForm({required this.profile});
  final MyProfile profile;
  @override
  ConsumerState<_EditProfileForm> createState() => _EditProfileFormState();
}

class _EditProfileFormState extends ConsumerState<_EditProfileForm> {
  late final TextEditingController _city;
  late final TextEditingController _occupation;
  late final TextEditingController _bio;
  late Set<String> _interests;
  late DateTime? _dateOfBirth;
  Map<String, List<String>> _errors = {};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final profile = widget.profile;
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

  String? _error(String key) => _errors[key]?.first;

  Future<void> _save() async {
    final city = _city.text.trim();
    final dobError = validateAdultDate(_dateOfBirth);
    if (dobError != null ||
        city.length < 2 ||
        !RegExp(r'\p{L}', unicode: true).hasMatch(city)) {
      showLocalMessage(context, dobError ?? 'Enter a valid city name.');
      return;
    }
    setState(() {
      _saving = true;
      _errors = {};
    });
    try {
      await ref
          .read(myProfileProvider.notifier)
          .save(
            dateOfBirth: _dateOfBirth!,
            city: city,
            bio: _bio.text,
            occupation: _occupation.text,
            interests: _interests.toList(),
          );
      if (!mounted) return;
      context.go(AppRoutes.profile);
      showLocalMessage(context, 'Profile updated.');
    } on CustomerApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _errors = error.fieldErrors;
      });
      if (error.fieldErrors.isEmpty) showLocalMessage(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final photo = ref.watch(profilePhotoProvider).valueOrNull;
    final l10n = EnglishText.instance;
    final choices = {...profileInterestChoices, ..._interests}.toList();
    final review = switch (photo?.review) {
      PhotoReview.pending => 'Under review. It will appear once approved.',
      PhotoReview.rejected =>
        photo?.reason == null
            ? 'Not approved. Please choose another photo.'
            : l10n.t('profile.edit.photo_rejected_reason', {
                'reason': photo!.reason,
              }),
      PhotoReview.approved => 'Approved.',
      _ => 'Add a clear photo of yourself.',
    };
    return PageScroll(
      children: [
        TextButton.icon(
          onPressed: () => context.go(AppRoutes.profile),
          icon: const Icon(Icons.arrow_back),
          label: Text('My profile'),
          style: TextButton.styleFrom(
            alignment: AlignmentDirectional.centerStart,
            foregroundColor: AppTokens.muted,
          ),
        ),
        PageHeading(
          eyebrow: 'Personal details',
          title: 'Edit profile',
          subtitle: 'Tell people a little about yourself.',
        ),
        AppCard(
          child: Row(
            children: [
              PeerAvatar(
                name: widget.profile.name,
                photoUrl: photo?.photo ?? widget.profile.photo,
                size: 56,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Profile photo',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      review,
                      style: const TextStyle(
                        color: AppTokens.muted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: photo?.uploading == true
                    ? null
                    : () => pickAndUploadProfilePhoto(context, ref),
                child: Text(photo?.uploading == true ? 'Uploading…' : 'Change'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        TextFormField(
          initialValue: widget.profile.name,
          readOnly: true,
          decoration: InputDecoration(
            labelText: 'Name',
            helperText: 'Your name cannot be changed here.',
          ),
        ),
        const SizedBox(height: 11),
        DateOfBirthField(
          value: _dateOfBirth,
          errorText: _error('date_of_birth'),
          onChanged: (value) => setState(() => _dateOfBirth = value),
        ),
        const SizedBox(height: 11),
        TextFormField(
          controller: _city,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: 'City *',
            errorText: _error('city'),
          ),
        ),
        const SizedBox(height: 11),
        TextFormField(
          controller: _occupation,
          textCapitalization: TextCapitalization.sentences,
          maxLength: 160,
          decoration: InputDecoration(
            labelText: 'Occupation',
            counterText: '',
            errorText: _error('occupation'),
          ),
        ),
        const SizedBox(height: 11),
        TextFormField(
          controller: _bio,
          maxLength: 500,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: 'Short introduction',
            errorText: _error('bio'),
          ),
        ),
        const SizedBox(height: 12),
        Text('Interests', style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 7,
          runSpacing: 5,
          children: choices
              .map(
                (item) => FilterChip(
                  label: Text(item),
                  selected: _interests.contains(item),
                  onSelected: (value) => setState(
                    () =>
                        value ? _interests.add(item) : _interests.remove(item),
                  ),
                ),
              )
              .toList(),
        ),
        if (_error('interests') != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _error('interests')!,
              style: const TextStyle(color: AppTokens.danger, fontSize: 12),
            ),
          ),
        const SizedBox(height: 22),
        GradientButton(
          label: _saving ? 'Saving…' : 'Save changes',
          icon: Icons.check,
          onPressed: _saving ? null : _save,
        ),
      ],
    );
  }
}

class _ProfileLink extends StatelessWidget {
  const _ProfileLink({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      child: Row(
        children: [
          Icon(icon, color: AppTokens.violet),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(color: AppTokens.muted, fontSize: 11),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppTokens.dim),
        ],
      ),
    ),
  );
}
