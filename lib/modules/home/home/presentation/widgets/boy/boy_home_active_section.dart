import 'package:flutter/material.dart';

import '../../../../../../core/text/text.dart';
import '../../../../../../shared/style/text_styles.dart';
import '../../../../../../shared/widgets/gradient_button.dart';
import '../../../../../discovery/domain/entities/active_profile.dart';
import '../../bloc/home_state.dart';
import '../home_skeleton_style.dart';
import 'boy_active_card.dart';
import 'boy_home_parts.dart';
import 'boy_home_skeletons.dart';
import 'boy_home_tokens.dart';

/// "Active Girls" on the boy's Home: the members online now in a horizontal
/// strip of compact cards (two fit across a phone), with its own loading,
/// error and empty states.
class BoyHomeActiveSection extends StatelessWidget {
  const BoyHomeActiveSection({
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
    final online = switch (section) {
      HomeSectionReady<ActiveProfiles>(:final value) => value.online,
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BoySectionHeader(
          eyebrow: text.discoveryOnlineEyebrow,
          dot: true,
          title: text.homeActiveGirlsTitle,
          body: text.homeActiveText,
        ),
        const SizedBox(height: 12),
        if (section is HomeSectionLoading<ActiveProfiles>)
          HomeSkeletonStyle.group(
            BoyPillRowSkeleton(
              pillLabel: text.homeActiveCount(0),
              linkLabel: text.homeViewAllOnline,
              dot: true,
            ),
          )
        else if (online != null)
          BoyPillRow(
            pill: BoyPill(
              label: text.homeActiveCount(online),
              dotColor: online == 0 ? BoyHomeTokens.dim : BoyHomeTokens.online,
            ),
            link: online > 0
                ? BoyLink(label: text.homeViewAllOnline, onPressed: onViewAll)
                : null,
          ),
        const SizedBox(height: BoyHomeTokens.gap),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = BoyActiveStrip.tileWidth(constraints.maxWidth);
            return switch (section) {
              HomeSectionLoading<ActiveProfiles>() => _loading(
                context,
                width,
                constraints.maxWidth,
              ),
              HomeSectionFailed<ActiveProfiles>() => _error(),
              HomeSectionReady<ActiveProfiles>(:final value) =>
                value.profiles.isEmpty
                    ? _empty()
                    : _strip(context, value, width, constraints.maxWidth),
            };
          },
        ),
      ],
    );
  }

  /// The strip bleeds [BoyActiveStrip.bleed] past the page padding on both
  /// sides so a card that peeks in runs to the screen edge, not to a cut.
  Widget _bleed(double contentWidth, Widget list) => OverflowBox(
    minWidth: contentWidth + 2 * BoyActiveStrip.bleed,
    maxWidth: contentWidth + 2 * BoyActiveStrip.bleed,
    child: list,
  );

  Widget _loading(BuildContext context, double width, double contentWidth) =>
      Semantics(
        label: appText.homeActiveLoading,
        child: HomeSkeletonStyle.group(
          BoyActiveStripSkeleton(width: width, contentWidth: contentWidth),
        ),
      );

  Widget _strip(
    BuildContext context,
    ActiveProfiles value,
    double width,
    double contentWidth,
  ) => SizedBox(
    height: BoyActiveStrip.height(context, width),
    child: _bleed(
      contentWidth,
      ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: BoyActiveStrip.bleed),
        itemCount: value.profiles.length,
        separatorBuilder: (_, _) =>
            const SizedBox(width: BoyActiveStrip.spacing),
        itemBuilder: (context, index) {
          final person = value.profiles[index];
          return BoyActiveCard(
            key: ValueKey('home-active-${person.profileKey}'),
            profile: person,
            width: width,
            likePending: pendingLikes.contains(person.profileKey),
            onOpenProfile: person.id == null
                ? null
                : () => onOpenProfile(person),
            onToggleLike: () => onToggleLike(person),
            onVideo: () => onVideo(person),
            onAudio: () => onAudio(person),
            onChat: person.id == null ? null : () => onChat(person),
          );
        },
      ),
    ),
  );

  Widget _error() => Semantics(
    liveRegion: true,
    child: BoyPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            appText.homeActiveLoadFailed,
            style: Styles.quicksand14.copyWith(color: BoyHomeTokens.text),
          ),
          const SizedBox(height: 12),
          AppOutlineButton(
            label: appText.homeTryAgain,
            icon: Icons.refresh_rounded,
            onPressed: onRetry,
          ),
        ],
      ),
    ),
  );

  Widget _empty() {
    final text = appText;
    return Semantics(
      liveRegion: true,
      child: BoyPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(
              Icons.people_outline,
              size: 24,
              color: BoyHomeTokens.accent,
            ),
            const SizedBox(height: 6),
            Text(
              text.homeActiveEmptyKicker,
              textAlign: TextAlign.center,
              style: BoyEyebrow.style,
            ),
            const SizedBox(height: 4),
            Text(
              text.homeActiveEmptyHeading,
              textAlign: TextAlign.center,
              style: Styles.quicksand16Bold.copyWith(color: BoyHomeTokens.text),
            ),
            const SizedBox(height: 4),
            Text(
              text.homeActiveEmptyText,
              textAlign: TextAlign.center,
              style: Styles.quicksand13.copyWith(color: BoyHomeTokens.muted),
            ),
            const SizedBox(height: BoyHomeTokens.gapM),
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
