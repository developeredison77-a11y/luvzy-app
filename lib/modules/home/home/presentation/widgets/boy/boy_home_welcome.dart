import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../../../core/text/text.dart';
import '../../../../../../shared/style/text_styles.dart';
import '../../../../../../shared/widgets/skeletons.dart';
import '../../../../../../shared/widgets/hero_call_anchor.dart';
import '../../../../../calls/random/presentation/random_call_action.dart';
import '../../bloc/home_state.dart';
import 'boy_home_parts.dart';
import 'boy_home_tokens.dart';

/// The welcome of the boy's Home: eyebrow, greeting, intro and the Start
/// Random Call and Explore People buttons. The buttons sit side by side when
/// both labels fit at the current width and text size, and stack otherwise;
/// Explore People is full width when the member cannot start random calls.
class BoyHomeWelcome extends StatelessWidget {
  const BoyHomeWelcome({
    required this.firstName,
    required this.readRole,
    required this.onExplore,
    super.key,
  });

  final String firstName;
  final String? Function() readRole;
  final VoidCallback onExplore;

  /// The greeting's style in a column [maxWidth] wide.
  static TextStyle greetingStyle(double maxWidth) => Styles.quicksandDynamic(
    size: maxWidth < 340 ? 24 : 26,
    weight: FontWeight.w700,
    color: BoyHomeTokens.text,
    height: 1.15,
  );

  @override
  Widget build(BuildContext context) {
    final text = appText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BoyEyebrow(text.homeHeroEyebrow),
        const SizedBox(height: 4),
        LayoutBuilder(
          builder: (context, constraints) => Semantics(
            header: true,
            child: Text(
              text.homeHeroGreeting(firstName),
              style: greetingStyle(constraints.maxWidth),
            ),
          ),
        ),
        const SizedBox(height: 8),
        BoyBody(text.homeHeroText, size: 15),
        const SizedBox(height: BoyHomeTokens.gapM),
        RandomCallAction(
          readRole: readRole,
          builder: (context, view) => view.eligible
              ? HeroCallAnchor(
                  child: BoyButtonPair(
                    primaryLabel: text.homeHeroStartRandomCall,
                    primaryIcon: Icons.videocam_rounded,
                    primaryBusy: view.busy,
                    onPrimary: view.start,
                    secondaryLabel: text.homeHeroExplore,
                    secondaryIcon: Icons.explore_outlined,
                    onSecondary: onExplore,
                  ),
                )
              : SizedBox(
                  width: double.infinity,
                  child: BoyOutlineButton(
                    label: text.homeHeroExplore,
                    icon: Icons.explore_outlined,
                    onPressed: onExplore,
                  ),
                ),
        ),
      ],
    );
  }
}

/// "Today's Activity": girls online, who liked the member and unread chats
/// as three compact columns, each opening its list. Each count loads on its
/// own; one that failed shows a dash. Falls back to stacked rows when a
/// column would be too narrow for its label.
class BoyHomeActivity extends StatelessWidget {
  const BoyHomeActivity({
    required this.online,
    required this.liked,
    required this.unread,
    required this.onOnline,
    required this.onLikes,
    required this.onChats,
    super.key,
  });

  final HomeSection<int> online;
  final HomeSection<int> liked;
  final HomeSection<int> unread;
  final VoidCallback onOnline;
  final VoidCallback onLikes;
  final VoidCallback onChats;

  /// How the three columns are drawn in [maxWidth]: stacked rows when a
  /// column would be too narrow (or the text is large), else columns whose
  /// labels read at [labelSize] on one line or two. [labels] are the short
  /// labels under the counts. The loading skeleton uses the same rule.
  static ({bool stacked, double labelSize, bool oneLine}) layoutFor(
    BuildContext context,
    double maxWidth,
    List<String> labels,
  ) {
    final column = (maxWidth - 2) / 3;
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    if (column < 80 || scale > 1.5) {
      return (stacked: true, labelSize: 12, oneLine: false);
    }
    // Labels read in full at 12 px when they fit one line,
    // else at 11 px; otherwise they wrap to two lines.
    final room = column - 8;
    double widest(double size) => labels
        .map(
          (label) => boyTextWidth(
            context,
            label,
            Styles.quicksandDynamic(size: size, weight: FontWeight.w600),
          ),
        )
        .reduce((a, b) => a > b ? a : b);
    final size = widest(12) <= room
        ? 12.0
        : widest(11) <= room
        ? 11.0
        : 12.0;
    return (
      stacked: false,
      labelSize: size,
      oneLine: size < 12 || widest(12) <= room,
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final loading =
        online is HomeSectionLoading<int> ||
        liked is HomeSectionLoading<int> ||
        unread is HomeSectionLoading<int>;
    final items = [
      _Item(
        key: const ValueKey('home-activity-online'),
        icon: Icons.circle,
        iconSize: 10,
        iconColor: BoyHomeTokens.online,
        count: online,
        label: (_) => text.homeActivityGirlsOnline,
        fullLabel: text.homeGirlsOnline,
        unknown: text.homeGirlsOnline('–'),
        onTap: onOnline,
      ),
      _Item(
        key: const ValueKey('home-activity-likes'),
        icon: Icons.favorite_rounded,
        iconColor: BoyHomeTokens.pink,
        count: liked,
        label: (_) => text.homeActivityLikedYou,
        fullLabel: text.homeLikedYouCount,
        unknown: text.homeLikedYouCount('–'),
        onTap: onLikes,
      ),
      _Item(
        key: const ValueKey('home-activity-chats'),
        icon: LucideIcons.messageCircle,
        iconColor: BoyHomeTokens.accent,
        count: unread,
        label: text.homeActivityUnreadChats,
        fullLabel: text.homeUnreadChats,
        unknown: text.homeUnreadChats(0).replaceFirst('0', '–'),
        onTap: onChats,
      ),
    ];
    return Semantics(
      container: true,
      label: loading ? text.homeTodayActivityLoading : null,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          BoyHomeTokens.gapM,
          14,
          BoyHomeTokens.gapM,
          12,
        ),
        decoration: BoyHomeTokens.cardDecoration(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.bolt_rounded,
                  size: 20,
                  color: BoyHomeTokens.coin,
                ),
                const SizedBox(width: 8),
                Expanded(child: BoyTitle(text.homeTodayActivity, size: 18)),
              ],
            ),
            const SizedBox(height: 4),
            LayoutBuilder(
              builder: (context, constraints) {
                final layout = layoutFor(context, constraints.maxWidth, [
                  for (final item in items) item.shortLabel,
                ]);
                if (layout.stacked) return _stacked(items);
                return _columns(
                  items,
                  layout.labelSize,
                  oneLine: layout.oneLine,
                );
              },
            ),
            const Divider(height: 16, color: BoyHomeTokens.border),
            Text(
              text.homeTodayActivityFoot,
              style: Styles.quicksand12Medium.copyWith(
                color: BoyHomeTokens.dim,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _columns(
    List<_Item> items,
    double labelSize, {
    required bool oneLine,
  }) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0)
            const VerticalDivider(
              width: 1,
              thickness: 1,
              indent: 10,
              endIndent: 10,
              color: BoyHomeTokens.border,
            ),
          Expanded(
            child: _Column(
              item: items[i],
              labelSize: labelSize,
              maxLines: oneLine ? 1 : 2,
            ),
          ),
        ],
      ],
    ),
  );

  Widget _stacked(List<_Item> items) =>
      Column(children: [for (final item in items) _Row(item: item)]);
}

class _Item {
  const _Item({
    required this.key,
    required this.icon,
    required this.iconColor,
    required this.count,
    required this.label,
    required this.fullLabel,
    required this.unknown,
    required this.onTap,
    this.iconSize = 18,
  });

  final Key key;
  final IconData icon;
  final double iconSize;
  final Color iconColor;
  final HomeSection<int> count;

  /// The short label under the count.
  final String Function(int count) label;

  /// The whole sentence (count and label) read out by screen readers.
  final String Function(int count) fullLabel;
  final String unknown;
  final VoidCallback onTap;

  String get semantics => switch (count) {
    HomeSectionReady<int>(:final value) => fullLabel(value),
    HomeSectionFailed<int>() => unknown,
    // Still loading: no count to announce (the card says it is loading).
    HomeSectionLoading<int>() => shortLabel,
  };

  String get shortLabel => switch (count) {
    HomeSectionReady<int>(:final value) => label(value),
    _ => label(0),
  };

  /// The count. While loading, the skeleton sits in a slot as tall as the
  /// count's own text line, so the labels below line up in every state.
  Widget number(BuildContext context, TextStyle style) => switch (count) {
    HomeSectionLoading<int>() => SizedBox(
      height: boyLineHeight(context, style),
      child: const Align(
        alignment: AlignmentDirectional.centerStart,
        child: SkeletonLine(width: 28, height: 18),
      ),
    ),
    HomeSectionFailed<int>() => Text('–', maxLines: 1, style: style),
    HomeSectionReady<int>(:final value) => Text(
      '$value',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    ),
  };
}

class _Column extends StatelessWidget {
  const _Column({
    required this.item,
    required this.labelSize,
    required this.maxLines,
  });

  final _Item item;
  final double labelSize;
  final int maxLines;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: item.semantics,
    excludeSemantics: true,
    child: InkWell(
      key: item.key,
      onTap: item.onTap,
      borderRadius: BorderRadius.circular(BoyHomeTokens.radiusSmall),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Column(
            // Counts share one line; a label that wraps hangs below it.
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(item.icon, size: item.iconSize, color: item.iconColor),
                  const SizedBox(width: 8),
                  Flexible(
                    child: item.number(
                      context,
                      Styles.quicksand24Bold.copyWith(
                        color: BoyHomeTokens.text,
                        height: 1.1,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                item.shortLabel,
                textAlign: TextAlign.center,
                maxLines: maxLines,
                overflow: TextOverflow.ellipsis,
                style: Styles.quicksandDynamic(
                  size: labelSize,
                  weight: FontWeight.w600,
                  color: BoyHomeTokens.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.item});

  final _Item item;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: item.semantics,
    excludeSemantics: true,
    child: InkWell(
      key: item.key,
      onTap: item.onTap,
      borderRadius: BorderRadius.circular(BoyHomeTokens.radiusSmall),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: BoyHomeTokens.tap),
        child: Row(
          children: [
            SizedBox(
              width: 22,
              child: Icon(
                item.icon,
                size: item.iconSize,
                color: item.iconColor,
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 44,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: item.number(
                  context,
                  Styles.quicksand18Bold.copyWith(color: BoyHomeTokens.text),
                ),
              ),
            ),
            Expanded(
              child: Text(
                item.shortLabel,
                style: Styles.quicksand14SemiBold.copyWith(
                  color: BoyHomeTokens.muted,
                ),
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: BoyHomeTokens.muted,
            ),
          ],
        ),
      ),
    ),
  );
}
