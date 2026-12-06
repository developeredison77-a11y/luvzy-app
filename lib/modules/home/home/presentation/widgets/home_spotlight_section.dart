import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../../../../spotlight/domain/entities/featured_member.dart';
import '../../../domain/entities/home_spotlight.dart';
import '../bloc/home_state.dart';

/// The Spotlight area of Home: today's featured member, then the member's
/// own booking status, or an invitation for boys to book. A part whose data
/// could not be loaded is left out.
class HomeSpotlightSection extends StatelessWidget {
  const HomeSpotlightSection({
    required this.section,
    required this.forGirl,
    required this.interested,
    required this.interestBusy,
    required this.onVideoCall,
    required this.onChat,
    required this.onToggleInterest,
    required this.onOpenSpotlight,
    super.key,
  });

  final HomeSection<HomeSpotlight> section;
  final bool forGirl;

  /// A girl's interest in the featured member; null while unknown.
  final bool? interested;
  final bool interestBusy;
  final void Function(FeaturedMember member) onVideoCall;
  final void Function(FeaturedMember member) onChat;
  final VoidCallback onToggleInterest;
  final VoidCallback onOpenSpotlight;

  @override
  Widget build(BuildContext context) => switch (section) {
    HomeSectionLoading<HomeSpotlight>() => _Skeleton(canBook: !forGirl),
    HomeSectionFailed<HomeSpotlight>() => const SizedBox.shrink(),
    HomeSectionReady<HomeSpotlight>(:final value) => _content(value),
  };

  Widget _content(HomeSpotlight value) {
    final settings = value.settings;
    final featured = value.featured;
    final booking = value.booking;
    // Only boys buy a Spotlight; the team picks the featured girls.
    final canBook = !forGirl && settings?.canBook != false;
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
          forGirl: forGirl,
          interested: interested,
          interestBusy: interestBusy,
          invite: invite,
          onVideoCall: () => onVideoCall(featured),
          onChat: () => onChat(featured),
          onToggleInterest: onToggleInterest,
          onOpenSpotlight: onOpenSpotlight,
        ),
      if (booking != null)
        _StatusCard(value: value, readOnly: forGirl, onOpen: onOpenSpotlight)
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

BoxDecoration _cardDecoration(BuildContext context, {bool highlight = false}) {
  final colors = AppColors.of(context);
  return BoxDecoration(
    color: highlight ? null : colors.surface,
    gradient: highlight
        ? const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF311C60), Color(0xFF1E1B3B), Color(0xFF27162F)],
          )
        : null,
    borderRadius: BorderRadius.circular(22),
    border: Border.all(color: colors.divider),
  );
}

class _FeaturedCard extends StatelessWidget {
  const _FeaturedCard({
    required this.member,
    required this.today,
    required this.forGirl,
    required this.interested,
    required this.interestBusy,
    required this.invite,
    required this.onVideoCall,
    required this.onChat,
    required this.onToggleInterest,
    required this.onOpenSpotlight,
  });

  final FeaturedMember member;
  final String today;
  final bool forGirl;
  final bool? interested;
  final bool interestBusy;
  final bool invite;
  final VoidCallback onVideoCall;
  final VoidCallback onChat;
  final VoidCallback onToggleInterest;
  final VoidCallback onOpenSpotlight;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final colors = AppColors.of(context);
    final age = member.age;
    final title = age == null ? member.name : '${member.name}, $age';
    final date = DateTime.tryParse(today);
    final bio = member.bio.trim();
    final isInterested = interested ?? false;
    return Container(
      decoration: _cardDecoration(context, highlight: true),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 4 / 3,
            child: Stack(
              fit: StackFit.expand,
              children: [
                MemberPhoto(name: member.name, photoUrl: member.photoUrl),
                if (date != null)
                  PositionedDirectional(
                    end: 12,
                    top: 12,
                    child: Semantics(
                      label:
                          '${text.homeSpotlightLabel}, '
                          '${DateFormat('d MMM').format(date)}',
                      excludeSemantics: true,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: const Color(0xCC211839),
                          borderRadius: BorderRadius.circular(14),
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
                                  color: Palette.eyebrow,
                                ),
                              ),
                              Text(
                                DateFormat('d').format(date),
                                style: Styles.quicksand20Bold.copyWith(
                                  color: Palette.white,
                                ),
                              ),
                              Text(
                                DateFormat('MMM').format(date),
                                style: Styles.quicksand11.copyWith(
                                  color: Palette.white,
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
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      size: 16,
                      color: Palette.gold,
                    ),
                    Text(
                      text.homeSpotlightLabel,
                      style: Styles.quicksand12Bold.copyWith(
                        color: Palette.gold,
                      ),
                    ),
                    Text(
                      text.homeSpotlightToday,
                      style: Styles.quicksand12.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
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
                              size: 18,
                              color: Palette.violet,
                            ),
                          ),
                        ),
                    ],
                  ),
                  style: Styles.quicksand22Bold.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 10,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (member.city.isNotEmpty)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.place_outlined,
                            size: 15,
                            color: colors.textMuted,
                          ),
                          const SizedBox(width: 3),
                          Flexible(
                            child: Text(
                              member.city,
                              style: Styles.quicksand12.copyWith(
                                color: colors.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox.square(
                          dimension: 8,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: member.online
                                  ? Palette.good
                                  : colors.textDim,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          member.online
                              ? text.homeSpotlightOnlineNow
                              : text.homeSpotlightFeaturedMember,
                          style: Styles.quicksand12.copyWith(
                            color: colors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (bio.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    '“$bio”',
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: Styles.quicksand13.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ],
                if (member.interests.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final interest in member.interests.take(3))
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors.surfaceHigh,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            child: Text(
                              interest,
                              style: Styles.quicksand11.copyWith(
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                if (forGirl)
                  AppOutlineButton(
                    label: isInterested
                        ? text.discoveryOnlineInterested
                        : text.discoveryProfileSendInterest,
                    icon: isInterested
                        ? Icons.check_rounded
                        : Icons.favorite_border_rounded,
                    onPressed: interested == null || interestBusy
                        ? null
                        : onToggleInterest,
                  )
                else
                  GradientButton(
                    label: text.homeSpotlightVideoCall,
                    icon: Icons.videocam_rounded,
                    onPressed: onVideoCall,
                  ),
                const SizedBox(height: 8),
                AppOutlineButton(
                  label: text.homeSpotlightChatNow,
                  icon: Icons.chat_bubble_outline_rounded,
                  onPressed: onChat,
                ),
                if (invite)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: onOpenSpotlight,
                      style: TextButton.styleFrom(
                        foregroundColor: Palette.violet,
                        minimumSize: const Size(0, 48),
                      ),
                      iconAlignment: IconAlignment.end,
                      icon: const Icon(Icons.arrow_forward_rounded, size: 16),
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
  const _StatusCard({
    required this.value,
    required this.readOnly,
    required this.onOpen,
  });

  final HomeSpotlight value;
  final bool readOnly;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final colors = AppColors.of(context);
    final booking = value.booking!;
    final active = value.bookingActive;
    final dates = booking.dates
        .where((date) => date.compareTo(value.today) > 0)
        .join(', ');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(context, highlight: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, color: Palette.gold),
              const SizedBox(width: 8),
              Expanded(child: Eyebrow(text.homeSpotlightStatusEyebrow)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            active
                ? text.homeSpotlightActiveTitle
                : text.homeSpotlightScheduledTitle,
            style: Styles.quicksand20Bold.copyWith(color: colors.textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            active
                ? text.homeSpotlightActiveText(booking.reference)
                : text.homeSpotlightScheduledText(dates),
            style: Styles.quicksand13.copyWith(color: colors.textMuted),
          ),
          const SizedBox(height: 12),
          if (readOnly)
            Row(
              children: [
                const Icon(Icons.check_rounded, size: 18, color: Palette.good),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    active
                        ? text.homeSpotlightFeaturedToday
                        : text.homeSpotlightScheduledLabel,
                    style: Styles.quicksand13Bold.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ],
            )
          else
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
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(context, highlight: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, color: Palette.gold),
              const SizedBox(width: 8),
              Expanded(child: Eyebrow(text.homeSpotlightPromoEyebrow)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            text.homeSpotlightPromoTitle,
            style: Styles.quicksand20Bold.copyWith(color: colors.textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            text.homeSpotlightPromoText,
            style: Styles.quicksand13.copyWith(color: colors.textMuted),
          ),
          const SizedBox(height: 12),
          if (enabled)
            GradientButton(
              label: text.homeSpotlightGetFeatured,
              icon: Icons.arrow_forward_rounded,
              onPressed: onOpen,
            )
          else
            Text(
              text.homeSpotlightUnavailable,
              style: Styles.quicksand13Bold.copyWith(color: colors.textMuted),
            ),
        ],
      ),
    );
  }
}

/// The loading placeholder: a card the size of the promotion it may become.
class _Skeleton extends StatelessWidget {
  const _Skeleton({required this.canBook});

  final bool canBook;

  @override
  Widget build(BuildContext context) => Semantics(
    label: appText.homeSpotlightLoading,
    child: SkeletonShimmer(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: _cardDecoration(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                SkeletonCircle(size: 24),
                SizedBox(width: 8),
                SkeletonLine(width: 130),
              ],
            ),
            const SizedBox(height: 12),
            const SkeletonLine(width: 220, height: 18),
            const SizedBox(height: 10),
            const SkeletonLine(),
            const SizedBox(height: 6),
            const FractionallySizedBox(widthFactor: .7, child: SkeletonLine()),
            if (canBook) ...[
              const SizedBox(height: 14),
              const LoadingSkeleton(height: 48, radius: 16),
            ],
          ],
        ),
      ),
    ),
  );
}
