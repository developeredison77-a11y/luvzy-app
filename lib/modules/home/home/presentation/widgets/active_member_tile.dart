import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../../../../discovery/domain/entities/active_profile.dart';

/// The size of the active members strip. Every part of a tile has a fixed
/// size except the name line, whose height follows the text scale, so the
/// strip's height is worked out from the tile's content (see [height])
/// instead of being a number that a large font can outgrow.
abstract final class ActiveStrip {
  static const tileWidth = 164.0;
  static const _borderWidth = 1.0;
  static const _padding = 8.0;
  static const _gap = 8.0;

  /// The photo is square and fills the tile's inner width.
  static const photoSize = tileWidth - 2 * (_padding + _borderWidth);

  /// Height of the row of actions (also the smallest comfortable tap target).
  static const actionHeight = 48.0;
  static const gap = 12.0;

  static TextStyle nameStyle(BuildContext context) =>
      Styles.quicksand13Bold.copyWith(color: AppColors.of(context).textPrimary);

  /// The strip's (and every tile's) height at the current text scale: the
  /// name line is measured with the same style and scaler the tile uses.
  static double height(BuildContext context) {
    final painter = TextPainter(
      // The name Text merges its style into the ambient one (height and so
      // on), so the measurement does too.
      text: TextSpan(
        text: 'Ag',
        style: DefaultTextStyle.of(context).style.merge(nameStyle(context)),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final nameHeight = painter.height;
    painter.dispose();
    return (2 * (_borderWidth + _padding) +
            photoSize +
            _gap +
            nameHeight +
            _gap +
            actionHeight)
        .ceilToDouble();
  }
}

/// One member online now in the Home strip: the photo with an Online badge
/// (opens the profile), the name and age, then the actions that suit them.
/// A girl's card (shown to a boy) has a like heart on the photo and the
/// video, audio and chat actions she offers; a boy's card (shown to a girl)
/// has the Interest toggle and chat.
class ActiveMemberTile extends StatelessWidget {
  const ActiveMemberTile({
    required this.profile,
    required this.forGirl,
    required this.likePending,
    required this.onOpenProfile,
    required this.onToggleLike,
    required this.onVideo,
    required this.onAudio,
    required this.onChat,
    super.key,
  });

  /// The strip is shown to a girl (the cards are boys) rather than a boy.
  final bool forGirl;
  final ActiveProfile profile;
  final bool likePending;

  /// Null when the member has no id to open.
  final VoidCallback? onOpenProfile;
  final VoidCallback onToggleLike;
  final VoidCallback onVideo;
  final VoidCallback onAudio;

  /// Null when the member has no id to chat with.
  final VoidCallback? onChat;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final colors = AppColors.of(context);
    final age = profile.age;
    final title = age == null ? profile.name : '${profile.name}, $age';
    return SizedBox(
      width: ActiveStrip.tileWidth,
      child: Container(
        padding: const EdgeInsets.all(ActiveStrip._padding),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: colors.divider),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _photo(context, text, title),
            const SizedBox(height: ActiveStrip._gap),
            Row(
              children: [
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ActiveStrip.nameStyle(context),
                  ),
                ),
                if (profile.verified) ...[
                  const SizedBox(width: 3),
                  Icon(
                    Icons.verified_rounded,
                    size: 14,
                    color: Palette.violet,
                    semanticLabel: text.discoveryOnlineVerified,
                  ),
                ],
              ],
            ),
            const SizedBox(height: ActiveStrip._gap),
            SizedBox(
              height: ActiveStrip.actionHeight,
              child: forGirl ? _boyCardActions(text) : _girlCardActions(text),
            ),
          ],
        ),
      ),
    );
  }

  Widget _photo(BuildContext context, AppText text, String title) {
    final liked = profile.liked;
    return SizedBox.square(
      dimension: ActiveStrip.photoSize,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Semantics(
              button: onOpenProfile != null,
              label: text.discoveryExploreOpenProfile(title),
              excludeSemantics: true,
              child: GestureDetector(
                onTap: onOpenProfile,
                child: MemberPhoto(
                  name: profile.name,
                  photoUrl: profile.photoUrl,
                ),
              ),
            ),
            PositionedDirectional(
              start: 6,
              top: 6,
              child: _OnlineBadge(label: text.discoveryOnlineBadge),
            ),
            if (!forGirl)
              PositionedDirectional(
                end: 2,
                top: 2,
                child: IconButton(
                  key: ValueKey('home-like-${profile.profileKey}'),
                  onPressed: likePending ? null : onToggleLike,
                  tooltip: liked
                      ? text.discoveryOnlineUnlikeLabel(profile.name)
                      : text.discoveryOnlineLikeLabel(profile.name),
                  style: _iconStyle(),
                  icon: Icon(
                    liked
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: liked ? Palette.pink : Palette.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _girlCardActions(AppText text) {
    final name = profile.name;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        if (profile.videoEnabled)
          IconButton(
            key: ValueKey('home-video-${profile.profileKey}'),
            onPressed: onVideo,
            tooltip: text.discoveryOnlineVideoCallLabel(name),
            style: _iconStyle(),
            icon: const Icon(Icons.videocam_rounded, color: Palette.violet),
          ),
        if (profile.audioEnabled)
          IconButton(
            key: ValueKey('home-audio-${profile.profileKey}'),
            onPressed: onAudio,
            tooltip: text.discoveryOnlineAudioCallLabel(name),
            style: _iconStyle(),
            icon: const Icon(Icons.call_rounded, color: Palette.violet),
          ),
        if (profile.chatEnabled) _chat(text),
      ],
    );
  }

  Widget _boyCardActions(AppText text) {
    final interested = profile.liked;
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            key: ValueKey('home-interest-${profile.profileKey}'),
            onPressed: likePending ? null : onToggleLike,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, ActiveStrip.actionHeight),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              foregroundColor: interested ? Palette.pink : Palette.violet,
              side: BorderSide(
                color: interested ? Palette.pink : Palette.violet,
              ),
            ),
            // The label keeps the user's text size; at very large scales it
            // ends with an ellipsis and the tooltip carries the full label.
            child: Tooltip(
              message: interested
                  ? text.discoveryOnlineInterested
                  : text.discoveryActionInterest,
              excludeFromSemantics: true,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    interested
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    size: 16,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      interested
                          ? text.discoveryOnlineInterested
                          : text.discoveryActionInterest,
                      style: Styles.quicksand12Bold,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      softWrap: false,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (profile.chatEnabled) _chat(text),
      ],
    );
  }

  Widget _chat(AppText text) => IconButton(
    key: ValueKey('home-chat-${profile.profileKey}'),
    onPressed: onChat,
    tooltip: text.discoveryOnlineChatLabel(profile.name),
    style: _iconStyle(),
    icon: const Icon(Icons.chat_bubble_outline_rounded),
  );

  static ButtonStyle _iconStyle() => IconButton.styleFrom(
    minimumSize: const Size.square(ActiveStrip.actionHeight),
    fixedSize: const Size.square(ActiveStrip.actionHeight),
    padding: EdgeInsets.zero,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );
}

class _OnlineBadge extends StatelessWidget {
  const _OnlineBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xCC211839),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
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
          const SizedBox(width: 5),
          Text(label, style: Styles.quicksand10.copyWith(color: Palette.white)),
        ],
      ),
    ),
  );
}

/// A loading placeholder with the same size and layout as an
/// [ActiveMemberTile] (photo, name line, action row).
class ActiveMemberTileSkeleton extends StatelessWidget {
  const ActiveMemberTileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final nameHeight =
        ActiveStrip.height(context) -
        (2 * (ActiveStrip._borderWidth + ActiveStrip._padding) +
            ActiveStrip.photoSize +
            2 * ActiveStrip._gap +
            ActiveStrip.actionHeight);
    return SizedBox(
      width: ActiveStrip.tileWidth,
      height: ActiveStrip.height(context),
      child: Container(
        padding: const EdgeInsets.all(ActiveStrip._padding),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: colors.divider),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const LoadingSkeleton(height: ActiveStrip.photoSize, radius: 14),
            const SizedBox(height: ActiveStrip._gap),
            SizedBox(
              height: nameHeight,
              child: const Align(
                alignment: AlignmentDirectional.centerStart,
                child: FractionallySizedBox(
                  widthFactor: .6,
                  child: SkeletonLine(height: 12),
                ),
              ),
            ),
            const SizedBox(height: ActiveStrip._gap),
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                SkeletonCircle(size: 36),
                SkeletonCircle(size: 36),
                SkeletonCircle(size: 36),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
