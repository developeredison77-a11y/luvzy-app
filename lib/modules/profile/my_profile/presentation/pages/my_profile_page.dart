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
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../../auth/gate/presentation/bloc/viewer_role.dart';
import '../../../../calls/call_alerts/presentation/widgets/call_alerts_sheet.dart';
import '../../../../calls/call_alerts/presentation/widgets/ring_device_required_dialog.dart';
import '../../../../ratings/domain/entities/host_rating.dart';
import '../../../domain/entities/my_profile.dart';
import '../../../domain/entities/profile_photo.dart';
import '../../../domain/usecases/set_presence.dart';
import '../bloc/my_profile_bloc.dart';
import '../bloc/my_profile_event.dart';
import '../bloc/my_profile_state.dart';
import '../widgets/my_profile_placeholders.dart';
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
    // The bloc refuses with a toast; no point asking first during a call.
    final now = bloc.state;
    if (now is MyProfileLoaded && now.presenceLocked) {
      bloc.add(const MyProfileSignOutRequested());
      return;
    }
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
          current is MyProfilePresenceSaved ||
          current is MyProfileSignOutRefused,
      listener: (context, state) {
        if (state is MyProfilePresenceFailed) {
          final bloc = context.read<MyProfileBloc>();
          ringDeviceRetryFailed(bloc, state.failure);
          void toast() =>
              AppToast.error(context, l10n.failureMessage(state.failure));
          if (state.failure.code == SetPresence.ringDeviceRequired) {
            handleRingDeviceRequired(
              context,
              bloc,
              state.failure,
              retry: () => bloc.add(const MyProfilePresenceChanged(true)),
              fallback: toast,
            );
          } else {
            toast();
          }
        } else if (state is MyProfileSignOutRefused) {
          AppToast.error(context, l10n.signOutInCallToast);
        } else if (state is MyProfilePresenceSaved) {
          ringDeviceRetryDone(context.read<MyProfileBloc>());
          AppToast.success(
            context,
            state.online
                ? l10n.commonToastPresenceOnline
                : l10n.commonToastPresenceOffline,
          );
        }
      },
      builder: (context, state) {
        // The next load's skeleton takes this page's shape.
        if (state is MyProfileLoaded) MyProfilePlaceholders.remember(state);
        return PageScroll(
          onRefresh: () => _refresh(context),
          children: [
            PageHeading(
              eyebrow: l10n.profileMyProfileEyebrow,
              title: l10n.commonNavMyProfile,
              subtitle: l10n.profileMyProfileSubtitle,
            ),
            ...switch (state) {
              MyProfileInitial() || MyProfileLoading() => [
                PageSkeleton(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: _loaded(
                      context,
                      MyProfilePlaceholders.loaded(girl: isGirlMember(context)),
                    ),
                  ),
                ),
              ],
              MyProfileFailure(:final failure) => [
                PageFailure(
                  title: l10n.profileMyProfileUnavailable,
                  failure: failure,
                  onRetry: () => context.read<MyProfileBloc>().add(
                    const MyProfileRetried(),
                  ),
                ),
              ],
              MyProfileLoaded() => _loaded(context, state),
            },
          ],
        );
      },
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
              onPressed: () => context.push(AppRoutes.editProfile),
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
          child: _PresenceSwitch(
            skeleton: inPageSkeleton(context),
            value: state.online,
            onChanged: state.presenceBusy || state.presenceLocked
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
              state.presenceLocked
                  ? l10n.presenceLockedInCallHint
                  : l10n.profileMyProfilePresenceHelp,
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
      if (profile.isGirl)
        ProfileLinkTile(
          key: const ValueKey('my-profile-call-setup'),
          icon: Icons.notifications_active_rounded,
          title: l10n.presenceCheckSetup,
          subtitle: l10n.callsChecklistTitle,
          onTap: () => showCallChecklistSheet(context),
        ),
      if (!profile.isGirl)
        ProfileLinkTile(
          icon: Icons.card_giftcard_rounded,
          title: l10n.referralsTitle,
          subtitle: l10n.referralsLinkSubtitle,
          onTap: () => context.push(AppRoutes.referrals),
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
        onTap: () => context.push(AppRoutes.settings),
      ),
      ProfileLinkTile(
        icon: Icons.shield_outlined,
        title: l10n.commonNavSafetyCenter,
        subtitle: l10n.profileMyProfileSafetySubtitle,
        onTap: () => context.push(AppRoutes.safety),
      ),
      ProfileLinkTile(
        icon: Icons.help_outline,
        title: l10n.commonNavHelpFaq,
        subtitle: l10n.profileMyProfileHelpSubtitle,
        onTap: () => context.push(AppRoutes.help),
      ),
      const SizedBox(height: 13),
      AppOutlineButton(
        label: l10n.authSignOutButton,
        icon: Icons.logout,
        busy: state.signingOut,
        onPressed: () => _signOut(context),
      ),
      const SizedBox(height: 8),
      SkeletonBone(
        child: OutlinedButton.icon(
          onPressed: () => context.push(AppRoutes.deleteAccount),
          icon: const Icon(Icons.person_remove_outlined),
          label: Text(l10n.safetyDeleteAccountAction),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 48),
            foregroundColor: Palette.danger,
            side: const BorderSide(color: Palette.danger),
          ),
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

/// The Online switch row; a skeleton draws its switch as one bone.
class _PresenceSwitch extends StatelessWidget {
  const _PresenceSwitch({
    required this.skeleton,
    required this.value,
    required this.onChanged,
    required this.title,
    required this.subtitle,
  });

  final bool skeleton;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Widget title;
  final Widget subtitle;

  @override
  Widget build(BuildContext context) => skeleton
      ? ListTile(
          contentPadding: EdgeInsets.zero,
          title: title,
          subtitle: subtitle,
          trailing: const SkeletonBone(
            child: SizedBox(
              width: 52,
              height: 32,
              child: ColoredBox(color: Palette.violet),
            ),
          ),
        )
      : SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: value,
          onChanged: onChanged == null
              ? null
              : (next) => _confirm(context, next, onChanged!),
          title: title,
          subtitle: subtitle,
        );

  /// Asks first, as the header switch does, so a stray touch never changes
  /// her presence; [change] runs only when she confirms.
  Future<void> _confirm(
    BuildContext context,
    bool goingOnline,
    ValueChanged<bool> change,
  ) async {
    final text = appText;
    final ok = await showConfirmDialog(
      context,
      title: goingOnline
          ? text.presenceConfirmOnlineTitle
          : text.presenceConfirmOfflineTitle,
      message: goingOnline
          ? text.presenceConfirmOnlineMessage
          : text.presenceConfirmOfflineMessage,
      confirm: goingOnline
          ? text.presenceConfirmOnlineAction
          : text.presenceConfirmOfflineAction,
    );
    if (ok == true && context.mounted) change(goingOnline);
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
