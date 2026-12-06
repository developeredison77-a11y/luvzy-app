import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../../../../discovery/domain/entities/active_profile.dart';
import '../bloc/home_state.dart';
import 'active_member_tile.dart';

/// "Active Girls" (shown to a boy) or "Active Boys" (shown to a girl): the
/// members online now in a horizontal strip, with its own loading, error
/// and empty states.
class HomeActiveSection extends StatelessWidget {
  const HomeActiveSection({
    required this.forGirl,
    required this.section,
    required this.pendingLikes,
    required this.onRetry,
    required this.onCheckAgain,
    required this.onViewAll,
    required this.onOpenProfile,
    required this.onToggleLike,
    required this.onVideo,
    required this.onAudio,
    required this.onChat,
    super.key,
  });

  /// The viewer is a girl (the cards are boys).
  final bool forGirl;
  final HomeSection<ActiveProfiles> section;
  final Set<String> pendingLikes;
  final VoidCallback onRetry;
  final VoidCallback onCheckAgain;
  final VoidCallback onViewAll;
  final void Function(ActiveProfile profile) onOpenProfile;
  final void Function(ActiveProfile profile) onToggleLike;
  final void Function(ActiveProfile profile) onVideo;
  final void Function(ActiveProfile profile) onAudio;
  final void Function(ActiveProfile profile) onChat;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final colors = AppColors.of(context);
    final online = switch (section) {
      HomeSectionReady<ActiveProfiles>(:final value) => value.online,
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const SizedBox.square(
              dimension: 8,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Palette.good,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                text.discoveryOnlineEyebrow,
                style: Styles.quicksandDynamic(
                  size: 11,
                  weight: FontWeight.w700,
                  color: Palette.eyebrow,
                  letterSpacing: 1.6,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Semantics(
          header: true,
          child: Text(
            forGirl ? text.homeActiveBoysTitle : text.homeActiveGirlsTitle,
            style: Styles.quicksand22Bold.copyWith(color: colors.textPrimary),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          text.homeActiveText,
          style: Styles.quicksand12.copyWith(color: colors.textMuted),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (section is HomeSectionLoading<ActiveProfiles>)
              const LoadingSkeleton(width: 110, height: 28, radius: 14)
            else if (online != null)
              _CountBadge(
                label: text.homeActiveCount(online),
                empty: online == 0,
              ),
            if (online != null && online > 0)
              TextButton.icon(
                onPressed: onViewAll,
                style: TextButton.styleFrom(
                  foregroundColor: Palette.violet,
                  minimumSize: const Size(0, 48),
                ),
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                label: Text(text.homeViewAllOnline),
              ),
          ],
        ),
        const SizedBox(height: 6),
        switch (section) {
          HomeSectionLoading<ActiveProfiles>() => _loading(context),
          HomeSectionFailed<ActiveProfiles>() => _error(context),
          HomeSectionReady<ActiveProfiles>(:final value) =>
            value.profiles.isEmpty ? _empty(context) : _strip(context, value),
        },
      ],
    );
  }

  Widget _loading(BuildContext context) => Semantics(
    label: appText.homeActiveLoading,
    child: SkeletonShimmer(
      child: SizedBox(
        height: ActiveStrip.height(context),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 3,
          separatorBuilder: (_, _) => const SizedBox(width: ActiveStrip.gap),
          itemBuilder: (_, _) => const ActiveMemberTileSkeleton(),
        ),
      ),
    ),
  );

  Widget _strip(BuildContext context, ActiveProfiles value) => SizedBox(
    height: ActiveStrip.height(context),
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: value.profiles.length,
      separatorBuilder: (_, _) => const SizedBox(width: ActiveStrip.gap),
      itemBuilder: (context, index) {
        final person = value.profiles[index];
        return ActiveMemberTile(
          key: ValueKey('home-active-${person.profileKey}'),
          profile: person,
          forGirl: forGirl,
          likePending: pendingLikes.contains(person.profileKey),
          onOpenProfile: person.id == null ? null : () => onOpenProfile(person),
          onToggleLike: () => onToggleLike(person),
          onVideo: () => onVideo(person),
          onAudio: () => onAudio(person),
          onChat: person.id == null ? null : () => onChat(person),
        );
      },
    ),
  );

  Widget _error(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      liveRegion: true,
      child: _Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              appText.homeActiveLoadFailed,
              style: Styles.quicksand14.copyWith(color: colors.textPrimary),
            ),
            const SizedBox(height: 10),
            AppOutlineButton(
              label: appText.homeTryAgain,
              icon: Icons.refresh_rounded,
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }

  Widget _empty(BuildContext context) {
    final text = appText;
    final colors = AppColors.of(context);
    return Semantics(
      liveRegion: true,
      child: _Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.people_outline, size: 30, color: Palette.violet),
            const SizedBox(height: 10),
            Text(
              text.homeActiveEmptyKicker,
              textAlign: TextAlign.center,
              style: Styles.quicksandDynamic(
                size: 11,
                weight: FontWeight.w700,
                color: Palette.eyebrow,
                letterSpacing: 1.6,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              text.homeActiveEmptyHeading,
              textAlign: TextAlign.center,
              style: Styles.quicksand16Bold.copyWith(color: colors.textPrimary),
            ),
            const SizedBox(height: 4),
            Text(
              text.homeActiveEmptyText,
              textAlign: TextAlign.center,
              style: Styles.quicksand12.copyWith(color: colors.textMuted),
            ),
            const SizedBox(height: 12),
            AppOutlineButton(
              label: text.homeCheckAgain,
              icon: Icons.refresh_rounded,
              onPressed: onCheckAgain,
            ),
          ],
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.divider),
      ),
      child: child,
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.label, required this.empty});

  final String label;
  final bool empty;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.divider),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: 8,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: empty ? colors.textDim : Palette.good,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: Styles.quicksand12Bold.copyWith(
                  color: colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
