import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/confirm_dialog.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../../../../ratings/domain/entities/host_rating.dart';
import '../../../domain/entities/my_profile.dart';
import '../../../domain/entities/profile_photo.dart';
import '../bloc/my_profile_bloc.dart';
import '../bloc/my_profile_event.dart';
import '../bloc/my_profile_state.dart';
import '../widgets/profile_link_tile.dart';

/// The member's own profile: how others see them, account links, presence
/// (hosts), sign out and account deletion.
class MyProfilePage extends StatelessWidget {
  const MyProfilePage({super.key});

  Future<void> _refresh(BuildContext context) {
    final done = Completer<void>();
    context.read<MyProfileBloc>().add(MyProfileRefreshRequested(done: done));
    return done.future;
  }

  Future<void> _signOut(BuildContext context) async {
    final l10n = appText;
    final bloc = context.read<MyProfileBloc>();
    final yes = await showConfirmDialog(
      context,
      title: l10n.profileMyProfileSignOutTitle,
      message: l10n.profileMyProfileSignOutMessage,
      confirm: l10n.authSignOutButton,
    );
    if (yes == true) bloc.add(const MyProfileSignOutRequested());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return BlocConsumer<MyProfileBloc, MyProfileState>(
      listenWhen: (previous, current) =>
          current is MyProfilePresenceFailed ||
          current is MyProfilePresenceSaved,
      listener: (context, state) {
        if (state is MyProfilePresenceFailed) {
          AppToast.error(context, l10n.failureMessage(state.failure));
        } else if (state is MyProfilePresenceSaved) {
          AppToast.success(
            context,
            state.online
                ? l10n.commonToastPresenceOnline
                : l10n.commonToastPresenceOffline,
          );
        }
      },
      builder: (context, state) => PageScroll(
        onRefresh: () => _refresh(context),
        children: [
          PageHeading(
            eyebrow: l10n.profileMyProfileEyebrow,
            title: l10n.commonNavMyProfile,
            subtitle: l10n.profileMyProfileSubtitle,
          ),
          ...switch (state) {
            MyProfileInitial() ||
            MyProfileLoading() => const [_MyProfileSkeleton()],
            MyProfileFailure(:final failure) => [
              PageFailure(
                title: l10n.profileMyProfileUnavailable,
                failure: failure,
                onRetry: () =>
                    context.read<MyProfileBloc>().add(const MyProfileRetried()),
              ),
            ],
            MyProfileLoaded() => _loaded(context, state),
          },
        ],
      ),
    );
  }

  /// "★ 4.3 · 12 ratings" from the server's totals, or "No ratings yet".
  static String _ratingsLine(RatingsSummary ratings) {
    final l10n = appText;
    final average = ratings.average;
    return average == null || ratings.total == 0
        ? l10n.profileMyProfileRatingsNone
        : l10n.profileMyProfileRatingsSummary(
            average.toStringAsFixed(1),
            ratings.total,
          );
  }

  List<Widget> _loaded(BuildContext context, MyProfileLoaded state) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final profile = state.profile;
    final age = profile.age;
    final details = [
      if (age != null) l10n.profileMyProfileAge(age),
      if (profile.city.isNotEmpty) profile.city,
    ].join(' · ');
    return [
      AppCard(
        gradient: const LinearGradient(
          colors: [Color(0xFF372064), Color(0xFF1B1C38)],
        ),
        child: Row(
          children: [
            MemberAvatar(
              name: profile.name,
              photoUrl: profile.photoUrl,
              size: 62,
              border: true,
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(profile.name, style: Styles.quicksand18Bold),
                  if (details.isNotEmpty)
                    Text(
                      details,
                      style: Styles.quicksand13.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                  const SizedBox(height: 2),
                  Text(
                    profile.isGirl
                        ? l10n.profileMyProfileAccountTypeGirl
                        : l10n.profileMyProfileAccountTypeBoy,
                    style: Styles.quicksand11Bold.copyWith(
                      color: Palette.violet,
                    ),
                  ),
                  if (state.photoReview == PhotoReview.pending)
                    Text(
                      l10n.profileMyProfilePhotoPending,
                      style: Styles.quicksand11.copyWith(color: Palette.gold),
                    ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => context.go(AppRoutes.editProfile),
              icon: const Icon(Icons.edit_outlined),
              tooltip: l10n.profileMyProfileEditTooltip,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Eyebrow(l10n.profileMyProfileAboutEyebrow),
            const SizedBox(height: 7),
            if (profile.occupation.isNotEmpty) ...[
              Text(
                profile.occupation,
                style: Styles.quicksand14.copyWith(color: colors.textMuted),
              ),
              const SizedBox(height: 4),
            ],
            Text(
              profile.bio.isEmpty ? l10n.profileMyProfileBioEmpty : profile.bio,
              style: Styles.quicksand14,
            ),
            if (profile.interests.isNotEmpty) ...[
              const SizedBox(height: 12),
              _InterestChips(profile: profile),
            ],
          ],
        ),
      ),
      if (profile.isGirl) ...[
        const SizedBox(height: 14),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: state.online,
            onChanged: state.presenceBusy
                ? null
                : (value) => context.read<MyProfileBloc>().add(
                    MyProfilePresenceChanged(value),
                  ),
            title: Text(
              state.online
                  ? l10n.commonPresenceOnline
                  : l10n.commonPresenceOffline,
              style: Styles.quicksand14Bold,
            ),
            subtitle: Text(
              l10n.profileMyProfilePresenceHelp,
              style: Styles.quicksand11.copyWith(color: colors.textMuted),
            ),
          ),
        ),
      ],
      const SizedBox(height: 15),
      if (profile.isGirl && state.ratings != null)
        ProfileLinkTile(
          icon: Icons.star_rounded,
          title: l10n.profileMyProfileRatingsTitle,
          subtitle: _ratingsLine(state.ratings!),
          onTap: () => context.push(AppRoutes.ratings),
        ),
      ProfileLinkTile(
        icon: Icons.favorite_border,
        title: l10n.profileMyProfileLikedYouTitle,
        subtitle: l10n.profileMyProfileLikesSubtitle,
        onTap: () => context.go(AppRoutes.likes),
      ),
      ProfileLinkTile(
        icon: Icons.favorite,
        title: l10n.commonNavMatches,
        subtitle: l10n.profileMyProfileMatchesSubtitle,
        onTap: () => context.go(AppRoutes.matches),
      ),
      ProfileLinkTile(
        icon: Icons.settings_outlined,
        title: l10n.commonNavSettings,
        subtitle: l10n.profileMyProfileSettingsSubtitle,
        onTap: () => context.go(AppRoutes.settings),
      ),
      ProfileLinkTile(
        icon: Icons.shield_outlined,
        title: l10n.commonNavSafetyCenter,
        subtitle: l10n.profileMyProfileSafetySubtitle,
        onTap: () => context.go(AppRoutes.safety),
      ),
      ProfileLinkTile(
        icon: Icons.help_outline,
        title: l10n.commonNavHelpFaq,
        subtitle: l10n.profileMyProfileHelpSubtitle,
        onTap: () => context.go(AppRoutes.help),
      ),
      const SizedBox(height: 13),
      AppOutlineButton(
        label: l10n.authSignOutButton,
        icon: Icons.logout,
        busy: state.signingOut,
        onPressed: () => _signOut(context),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: () => context.go(AppRoutes.deleteAccount),
        icon: const Icon(Icons.person_remove_outlined),
        label: Text(l10n.safetyDeleteAccountAction),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          foregroundColor: Palette.danger,
          side: const BorderSide(color: Palette.danger),
        ),
      ),
      const SizedBox(height: 12),
      StateNote(
        icon: Icons.lock_outline,
        title: l10n.profileMyProfileAccountTitle,
        message: l10n.profileMyProfileAccountMessage,
      ),
    ];
  }
}

class _InterestChips extends StatelessWidget {
  const _InterestChips({required this.profile});

  final MyProfile profile;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final interest in profile.interests)
        Chip(
          label: Text(interest),
          side: BorderSide(color: AppColors.of(context).divider),
        ),
    ],
  );
}

/// First-load placeholder: profile header card (avatar, name and handle
/// lines), a stat row and the about / link cards.
class _MyProfileSkeleton extends StatelessWidget {
  const _MyProfileSkeleton();

  @override
  Widget build(BuildContext context) => Semantics(
    label: appText.commonLoading,
    child: ExcludeSemantics(
      child: SkeletonShimmer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                SkeletonCircle(size: 84),
                SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonLine(width: 150, height: 18),
                      SizedBox(height: 9),
                      SkeletonLine(width: 100),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const Row(
              children: [
                Expanded(child: LoadingSkeleton(height: 56, radius: 16)),
                SizedBox(width: 10),
                Expanded(child: LoadingSkeleton(height: 56, radius: 16)),
                SizedBox(width: 10),
                Expanded(child: LoadingSkeleton(height: 56, radius: 16)),
              ],
            ),
            const SizedBox(height: 14),
            const LoadingSkeleton(height: 120, radius: 22),
            const SizedBox(height: 14),
            const LoadingSkeleton(height: 64, radius: 22),
            const SizedBox(height: 10),
            const LoadingSkeleton(height: 64, radius: 22),
          ],
        ),
      ),
    ),
  );
}
