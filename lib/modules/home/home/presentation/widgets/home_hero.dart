import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/hero_call_anchor.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../bloc/home_state.dart';
import 'home_placeholders.dart';
import 'home_random_call.dart';
import 'home_skeleton_style.dart';

/// The Home hero: the welcome, the Start Random Call (boys) and Explore
/// People buttons, and the "Today's Activity" panel with how many members
/// are online, how many liked the member and how many chats are unread.
/// Each count loads on its own; one that failed shows a dash.
class HomeHero extends StatelessWidget {
  const HomeHero({
    required this.firstName,
    required this.forGirl,
    required this.online,
    required this.liked,
    required this.unread,
    required this.readRole,
    required this.onExplore,
    required this.onOnline,
    required this.onLikes,
    required this.onChats,
    super.key,
  });

  final String firstName;

  /// The viewer is a girl (the members online are boys).
  final bool forGirl;
  final HomeSection<int> online;
  final HomeSection<int> liked;
  final HomeSection<int> unread;
  final String? Function() readRole;

  /// Null hides the Explore button (girls have no Explore).
  final VoidCallback? onExplore;
  final VoidCallback onOnline;
  final VoidCallback onLikes;
  final VoidCallback onChats;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: Glass.fill,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Glass.borderStrong),
            boxShadow: Glass.glow(),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Eyebrow(text.homeHeroEyebrow),
              const SizedBox(height: 8),
              Semantics(
                header: true,
                child: Text(
                  text.homeHeroGreeting(firstName),
                  style: Styles.quicksand28Bold.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                text.homeHeroText,
                style: Styles.quicksand14.copyWith(color: colors.textMuted),
              ),
              if (onExplore case final explore?) ...[
                const SizedBox(height: 16),
                HomeRandomCall(
                  readRole: readRole,
                  builder: (context, view) => view.eligible
                      ? Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: HeroCallAnchor(
                            child: GradientButton(
                              label: text.homeHeroStartRandomCall,
                              icon: Icons.videocam_rounded,
                              busy: view.busy,
                              onPressed: view.start,
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                AppOutlineButton(
                  label: text.homeHeroExplore,
                  icon: Icons.explore_outlined,
                  onPressed: explore,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        _Activity(
          title: text.homeTodayActivity,
          foot: text.homeTodayActivityFoot,
          loading:
              online is HomeSectionLoading<int> ||
              liked is HomeSectionLoading<int> ||
              unread is HomeSectionLoading<int>,
          rows: [
            _ActivityRow(
              key: const ValueKey('home-activity-online'),
              icon: Icons.circle,
              iconSize: 10,
              iconColor: Palette.good,
              count: online,
              label: (n) =>
                  forGirl ? text.homeBoysOnline(n) : text.homeGirlsOnline(n),
              unknownLabel: forGirl
                  ? text.homeBoysOnline('–')
                  : text.homeGirlsOnline('–'),
              onTap: onOnline,
            ),
            _ActivityRow(
              key: const ValueKey('home-activity-likes'),
              icon: Icons.favorite_rounded,
              iconColor: Palette.pink,
              count: liked,
              label: text.homeLikedYouCount,
              unknownLabel: text.homeLikedYouCount('–'),
              onTap: onLikes,
            ),
            _ActivityRow(
              key: const ValueKey('home-activity-chats'),
              icon: LucideIcons.messageCircle,
              iconColor: Palette.violet,
              count: unread,
              label: text.homeUnreadChats,
              unknownLabel: text.homeUnreadChats(0).replaceFirst('0', '–'),
              onTap: onChats,
            ),
          ],
        ),
      ],
    );
  }
}

class _Activity extends StatelessWidget {
  const _Activity({
    required this.title,
    required this.foot,
    required this.loading,
    required this.rows,
  });

  final String title;
  final String foot;
  final bool loading;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      container: true,
      label: loading ? appText.homeTodayActivityLoading : null,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        decoration: BoxDecoration(
          gradient: Glass.fill,
          borderRadius: BorderRadius.circular(Glass.cardRadius),
          border: Border.all(color: Glass.border),
          boxShadow: Glass.glow(),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.bolt_rounded, size: 18, color: Palette.gold),
                const SizedBox(width: 6),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: Styles.quicksand16Bold.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            ...rows,
            const SizedBox(height: 2),
            Text(
              foot,
              style: Styles.quicksand11.copyWith(color: colors.textDim),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({
    required this.icon,
    required this.iconColor,
    required this.count,
    required this.label,
    required this.unknownLabel,
    required this.onTap,
    this.iconSize = 18,
    super.key,
  });

  final IconData icon;
  final double iconSize;
  final Color iconColor;
  final HomeSection<int> count;
  final String Function(int count) label;
  final String unknownLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final section = count;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            SizedBox(
              width: 22,
              child: Icon(icon, size: iconSize, color: iconColor),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: switch (section) {
                // A placeholder count in the label's own line, as a bone.
                HomeSectionLoading<int>() => HomeSkeletonStyle.part(
                  context,
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: _label(context, label(HomePlaceholders.count)),
                  ),
                ),
                HomeSectionFailed<int>() => _label(context, unknownLabel),
                HomeSectionReady<int>(:final value) => _label(
                  context,
                  label(value),
                ),
              },
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: colors.textMuted,
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(BuildContext context, String value) => Text(
    value,
    style: Styles.quicksand14Bold.copyWith(
      color: AppColors.of(context).textPrimary,
    ),
  );
}
