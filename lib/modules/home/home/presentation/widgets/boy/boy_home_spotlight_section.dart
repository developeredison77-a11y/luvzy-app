import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:intl/intl.dart';

import '../../../../../../core/text/text.dart';
import '../../../../../../shared/style/glass.dart';
import '../../../../../../shared/style/text_styles.dart';
import '../../../../../../shared/widgets/gradient_button.dart';
import '../../../../../../shared/widgets/member_avatar.dart';
import '../../../../../../shared/widgets/page_skeleton.dart';
import '../../../../../spotlight/domain/entities/featured_member.dart';
import '../../../../domain/entities/home_spotlight.dart';
import '../../bloc/home_state.dart';
import '../home_placeholders.dart';
import '../home_skeleton_style.dart';
import 'boy_home_parts.dart';
import 'boy_home_tokens.dart';

/// The Spotlight area of the boy's Home: today's featured member, then the
/// member's own booking status, or an invitation to book. A part whose data
/// could not be loaded is left out.
class BoyHomeSpotlightSection extends StatelessWidget {
  const BoyHomeSpotlightSection({
    required this.section,
    required this.onVideoCall,
    required this.onChat,
    required this.onOpenSpotlight,
    super.key,
  });

  final HomeSection<HomeSpotlight> section;
  final void Function(FeaturedMember member) onVideoCall;
  final void Function(FeaturedMember member) onChat;
  final VoidCallback onOpenSpotlight;

  @override
  Widget build(BuildContext context) => switch (section) {
    // Loading draws the featured card with a placeholder member.
    HomeSectionLoading<HomeSpotlight>() => HomeSkeletonStyle.part(
      context,
      _content(HomePlaceholders.spotlight(forGirl: false)),
      label: appText.homeSpotlightLoading,
    ),
    HomeSectionFailed<HomeSpotlight>() => const SizedBox.shrink(),
    HomeSectionReady<HomeSpotlight>(:final value) => _content(value),
  };

  Widget _content(HomeSpotlight value) {
    final settings = value.settings;
    final featured = value.featured;
    final booking = value.booking;
    final canBook = settings?.canBook != false;
    final invite =
        canBook &&
        booking == null &&
        settings != null &&
        settings.visible &&
        settings.enabled;
    final children = <Widget>[
      if (featured != null)
        _FeaturedCard(
          member: featured,
          today: value.today,
          invite: invite,
          onVideoCall: () => onVideoCall(featured),
          onChat: () => onChat(featured),
          onOpenSpotlight: onOpenSpotlight,
        ),
      if (booking != null)
        _StatusCard(value: value, onOpen: onOpenSpotlight)
      else if (canBook &&
          featured == null &&
          settings != null &&
          settings.visible)
        _PromotionCard(enabled: settings.enabled, onOpen: onOpenSpotlight),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          children[i],
        ],
      ],
    );
  }
}

/// The gold sparkle that leads every Spotlight card label.
class _Sparkle extends StatelessWidget {
  const _Sparkle();

  @override
  Widget build(BuildContext context) => const Icon(
    Icons.auto_awesome_rounded,
    size: 22,
    color: BoyHomeTokens.coin,
  );
}

class _FeaturedCard extends StatelessWidget {
  const _FeaturedCard({
    required this.member,
    required this.today,
    required this.invite,
    required this.onVideoCall,
    required this.onChat,
    required this.onOpenSpotlight,
  });

  final FeaturedMember member;
  final String today;
  final bool invite;
  final VoidCallback onVideoCall;
  final VoidCallback onChat;
  final VoidCallback onOpenSpotlight;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final age = member.age;
    final title = age == null ? member.name : '${member.name}, $age';
    final date = DateTime.tryParse(today);
    final bio = member.bio.trim();
    return Container(
      decoration: BoyHomeTokens.cardDecoration(tinted: true, glow: true),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 170,
            child: Stack(
              fit: StackFit.expand,
              children: [
                MemberPhoto(name: member.name, photoUrl: member.photoUrl),
                if (date != null)
                  PositionedDirectional(
                    end: 12,
                    top: 12,
                    // The sheet is drawn as it is (dark, over the photo bone) with its
                    // three lines as bones.
                    child: Semantics(
                      label:
                          '${text.homeSpotlightLabel}, '
                          '${DateFormat('d MMM').format(date)}',
                      excludeSemantics: true,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Glass.sheetFill,
                          borderRadius: BorderRadius.circular(
                            BoyHomeTokens.radiusSmall,
                          ),
                          border: Border.all(color: Glass.border),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                text.homeSpotlightBadge,
                                style: Styles.quicksand10Bold.copyWith(
                                  color: BoyHomeTokens.eyebrow,
                                ),
                              ),
                              Text(
                                DateFormat('d').format(date),
                                style: Styles.quicksand20Bold.copyWith(
                                  color: BoyHomeTokens.text,
                                ),
                              ),
                              Text(
                                DateFormat('MMM').format(date),
                                style: Styles.quicksand11.copyWith(
                                  color: BoyHomeTokens.text,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(BoyHomeTokens.gapM),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Icon(
                      Icons.auto_awesome_rounded,
                      size: 18,
                      color: BoyHomeTokens.coin,
                    ),
                    Text(
                      text.homeSpotlightLabel,
                      style: Styles.quicksand13Bold.copyWith(
                        color: BoyHomeTokens.coin,
                      ),
                    ),
                    Text(
                      text.homeSpotlightToday,
                      style: Styles.quicksand13.copyWith(
                        color: BoyHomeTokens.muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: title),
                      if (member.verified)
                        const WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Padding(
                            padding: EdgeInsetsDirectional.only(start: 6),
                            child: Icon(
                              Icons.verified_rounded,
                              size: 20,
                              color: BoyHomeTokens.accent,
                            ),
                          ),
                        ),
                    ],
                  ),
                  style: Styles.quicksand24Bold.copyWith(
                    color: BoyHomeTokens.text,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 12,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (member.city.isNotEmpty)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.place_outlined,
                            size: 16,
                            color: BoyHomeTokens.muted,
                          ),
                          const SizedBox(width: 3),
                          Flexible(
                            child: Text(
                              member.city,
                              style: Styles.quicksand13.copyWith(
                                color: BoyHomeTokens.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SkeletonBone(
                          child: SizedBox.square(
                            dimension: 8,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: member.online
                                    ? BoyHomeTokens.online
                                    : BoyHomeTokens.dim,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            member.online
                                ? text.homeSpotlightOnlineNow
                                : text.homeSpotlightFeaturedMember,
                            style: Styles.quicksand13.copyWith(
                              color: BoyHomeTokens.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (bio.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    '“$bio”',
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: Styles.quicksand14.copyWith(
                      color: BoyHomeTokens.text,
                      height: 1.35,
                    ),
                  ),
                ],
                if (member.interests.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final interest in member.interests.take(3))
                        SkeletonBone(
                          radius: Glass.pillRadius,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: Glass.pillFill,
                              borderRadius: BorderRadius.circular(
                                Glass.pillRadius,
                              ),
                              border: Border.all(color: Glass.border),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              child: Text(
                                interest,
                                style: Styles.quicksand12.copyWith(
                                  color: BoyHomeTokens.text,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: BoyHomeTokens.gapM),
                BoyButtonPair(
                  primaryLabel: text.homeSpotlightVideoCall,
                  primaryIcon: Icons.videocam_rounded,
                  onPrimary: onVideoCall,
                  secondaryLabel: text.homeSpotlightChatNow,
                  secondaryIcon: LucideIcons.messageCircle,
                  onSecondary: onChat,
                ),
                if (invite)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      onPressed: onOpenSpotlight,
                      style: TextButton.styleFrom(
                        foregroundColor: BoyHomeTokens.eyebrow,
                        minimumSize: const Size(0, BoyHomeTokens.tap),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        textStyle: Styles.quicksand14Bold,
                      ),
                      iconAlignment: IconAlignment.end,
                      icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                      label: Text(text.homeSpotlightGetFeaturedForDay),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.value, required this.onOpen});

  final HomeSpotlight value;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final booking = value.booking!;
    final active = value.bookingActive;
    final dates = booking.dates
        .where((date) => date.compareTo(value.today) > 0)
        .join(', ');
    return Container(
      padding: const EdgeInsets.all(BoyHomeTokens.gapM),
      decoration: BoyHomeTokens.cardDecoration(tinted: true, glow: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const _Sparkle(),
              const SizedBox(width: BoyHomeTokens.gap),
              Expanded(child: BoyEyebrow(text.homeSpotlightStatusEyebrow)),
            ],
          ),
          const SizedBox(height: BoyHomeTokens.gap),
          BoyTitle(
            active
                ? text.homeSpotlightActiveTitle
                : text.homeSpotlightScheduledTitle,
            size: 22,
          ),
          const SizedBox(height: 6),
          BoyBody(
            active
                ? text.homeSpotlightActiveText(booking.reference)
                : text.homeSpotlightScheduledText(dates),
          ),
          const SizedBox(height: BoyHomeTokens.gapM),
          AppOutlineButton(
            label: active
                ? text.homeSpotlightManage
                : text.homeSpotlightViewBooking,
            icon: Icons.arrow_forward_rounded,
            onPressed: onOpen,
          ),
        ],
      ),
    );
  }
}

class _PromotionCard extends StatelessWidget {
  const _PromotionCard({required this.enabled, required this.onOpen});

  final bool enabled;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    return Container(
      padding: const EdgeInsets.all(BoyHomeTokens.gapM),
      decoration: BoyHomeTokens.cardDecoration(tinted: true, glow: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const _Sparkle(),
              const SizedBox(width: BoyHomeTokens.gap),
              Expanded(child: BoyEyebrow(text.homeSpotlightPromoEyebrow)),
            ],
          ),
          const SizedBox(height: BoyHomeTokens.gap),
          BoyTitle(text.homeSpotlightPromoTitle, size: 20, maxLines: 2),
          const SizedBox(height: 6),
          BoyBody(text.homeSpotlightPromoText, size: 15),
          const SizedBox(height: BoyHomeTokens.gapM),
          if (enabled)
            GradientButton(
              label: text.homeSpotlightGetFeatured,
              icon: Icons.arrow_forward_rounded,
              onPressed: onOpen,
            )
          else
            Text(
              text.homeSpotlightUnavailable,
              style: Styles.quicksand13Bold.copyWith(
                color: BoyHomeTokens.muted,
              ),
            ),
        ],
      ),
    );
  }
}
