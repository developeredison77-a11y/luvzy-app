import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../../../shared/widgets/page_scroll.dart';

/// Boys: the entry to random calls (the Calls page offers the options).
class RandomCallCard extends StatelessWidget {
  const RandomCallCard({required this.onTap, super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final colors = AppColors.of(context);
    return AppCard(
      gradient: const LinearGradient(
        colors: [Color(0xFF311C60), Color(0xFF1E1B3B), Color(0xFF27162F)],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Eyebrow(text.homeRandomCallEyebrow),
                const SizedBox(height: 5),
                Text(
                  text.homeRandomCallTitle,
                  style: Styles.quicksand14Bold.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  text.homeRandomCallSubtitle,
                  style: Styles.quicksand12.copyWith(color: colors.textMuted),
                ),
              ],
            ),
          ),
          IconButton.filled(
            onPressed: onTap,
            icon: const Icon(Icons.video_call_outlined),
            tooltip: text.homeRandomCallTooltip,
          ),
        ],
      ),
    );
  }
}

/// The member's name, age and city; opens the profile editor.
class HomeProfileCard extends StatelessWidget {
  const HomeProfileCard({
    required this.name,
    required this.city,
    required this.isGirl,
    required this.onTap,
    this.age,
    this.photoUrl,
    super.key,
  });

  final String name;
  final int? age;
  final String city;
  final bool isGirl;
  final String? photoUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final colors = AppColors.of(context);
    final subtitle = city.isEmpty
        ? (isGirl ? text.homeProfileGirl : text.homeProfileBoy)
        : (isGirl
              ? text.homeProfileCityGirl(city)
              : text.homeProfileCityBoy(city));
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          MemberAvatar(name: name, photoUrl: photoUrl, size: 50),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  age == null ? name : '$name, $age',
                  style: Styles.quicksand14Bold.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                Text(
                  subtitle,
                  style: Styles.quicksand11.copyWith(color: colors.textMuted),
                ),
              ],
            ),
          ),
          const Icon(Icons.edit_outlined, color: Palette.violet),
        ],
      ),
    );
  }
}

/// A card with a heading and a line of text (posts, levels and goals are
/// not available yet; the cards keep their place in the layout).
class HomeNoteCard extends StatelessWidget {
  const HomeNoteCard({required this.title, required this.message, super.key});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Styles.quicksand17Bold.copyWith(color: colors.textPrimary),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: Styles.quicksand12.copyWith(color: colors.textMuted),
          ),
        ],
      ),
    );
  }
}

/// Girls: whether members can call her, with a switch.
class PresenceCard extends StatelessWidget {
  const PresenceCard({
    required this.online,
    required this.busy,
    required this.onToggle,
    super.key,
  });

  final bool online;

  /// A change is on its way to the server.
  final bool busy;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final colors = AppColors.of(context);
    return AppCard(
      child: Row(
        children: [
          Icon(
            Icons.circle,
            size: 12,
            color: online ? Palette.good : colors.textDim,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  online ? text.homePresenceOnline : text.homePresenceOffline,
                  style: Styles.quicksand14Bold.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                Text(
                  text.homePresenceHint,
                  style: Styles.quicksand11.copyWith(color: colors.textMuted),
                ),
              ],
            ),
          ),
          Switch(value: online, onChanged: busy ? null : onToggle),
        ],
      ),
    );
  }
}

/// Boys: the coin balance, exactly as the server reports it (a dash while
/// it is unknown); opens the wallet.
class WalletCard extends StatelessWidget {
  const WalletCard({required this.balance, required this.onTap, super.key});

  final int? balance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final colors = AppColors.of(context);
    return AppCard(
      onTap: onTap,
      gradient: const LinearGradient(
        colors: [Color(0xFF33205E), Color(0xFF1A2140)],
      ),
      child: Row(
        children: [
          const Icon(Icons.star_rounded, color: Palette.gold, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  text.homeBalanceTitle,
                  style: Styles.quicksand14Bold.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                Text(
                  text.homeBalanceSubtitle(balance ?? '—'),
                  style: Styles.quicksand12.copyWith(color: colors.textMuted),
                ),
              ],
            ),
          ),
          Icon(Icons.arrow_forward, color: colors.textMuted),
        ],
      ),
    );
  }
}

/// The daily-goal placeholder.
class GoalCard extends StatelessWidget {
  const GoalCard({super.key});

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final colors = AppColors.of(context);
    return AppCard(
      child: Row(
        children: [
          const Icon(Icons.donut_large, color: Palette.violet, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  text.homeGoalTitle,
                  style: Styles.quicksand14Bold.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                Text(
                  text.homeGoalMessage,
                  style: Styles.quicksand12.copyWith(color: colors.textMuted),
                ),
              ],
            ),
          ),
          Text('—', style: Styles.quicksand22.copyWith(color: colors.textDim)),
        ],
      ),
    );
  }
}

/// The level placeholder.
class LevelCard extends StatelessWidget {
  const LevelCard({super.key});

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final colors = AppColors.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            text.homeLevelTitle,
            style: Styles.quicksand14Bold.copyWith(color: colors.textPrimary),
          ),
          const SizedBox(height: 10),
          LinearProgressIndicator(
            value: 0,
            color: Palette.violet,
            backgroundColor: colors.surfaceHigh,
            minHeight: 7,
          ),
          const SizedBox(height: 7),
          Text(
            text.homeLevelMessage,
            style: Styles.quicksand11.copyWith(color: colors.textMuted),
          ),
        ],
      ),
    );
  }
}

/// One shortcut chip of [QuickLinksCard].
class QuickLink {
  const QuickLink({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
}

/// Shortcuts to the main pages.
class QuickLinksCard extends StatelessWidget {
  const QuickLinksCard({required this.links, super.key});

  final List<QuickLink> links;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return AppCard(
      child: Wrap(
        spacing: 9,
        runSpacing: 9,
        children: [
          for (final link in links)
            ActionChip(
              avatar: Icon(link.icon, size: 17, color: Palette.violet),
              label: Text(link.label),
              onPressed: link.onTap,
              backgroundColor: colors.surfaceRaised,
              side: BorderSide(color: colors.divider),
            ),
        ],
      ),
    );
  }
}
