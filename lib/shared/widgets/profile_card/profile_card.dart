import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/text/text.dart';
import '../../style/glass.dart';
import '../../style/palette.dart';
import '../../style/text_styles.dart';
import '../member_avatar.dart';
import '../page_skeleton.dart';

/// Colors of the shared member card. They belong to the card: the shared
/// [Palette] and `AppColors` stay as they are.
abstract final class ProfileCardTokens {
  /// Outline of the round action buttons and the pill (white at 22%).
  static const outline = Color(0x38FFFFFF);

  /// The dark circle behind the heart and the Online pill background.
  static const scrim = Color(0xB30B0D1A);
  static const pillScrim = Color(0x80000000);

  static const text = Color(0xFFF5F5FA);
  static const muted = Color(0xFFB4B6C7);
  static const online = Palette.good;
  static const verified = Palette.violet;
  static const heart = Palette.pink;

  /// Fill of the video button.
  static const videoGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Palette.purple, Palette.violet],
  );

  /// Lets the face stay in view when the photo is cropped.
  static const photoAlignment = Alignment(0, -0.35);
}

/// What a round or pill button under the photo does.
enum ProfileCardActionKind { video, audio, chat, interest }

/// One button under the photo. [onPressed] null disables it (shown at 45%).
/// [label] is the text of an [ProfileCardActionKind.interest] pill; [active]
/// fills its heart. [busy] shows a spinner and disables the button.
class ProfileCardAction {
  const ProfileCardAction({
    required this.kind,
    required this.key,
    required this.tooltip,
    required this.onPressed,
    this.label,
    this.active = false,
    this.busy = false,
    this.fitLabels = const [],
  });

  final ProfileCardActionKind kind;

  /// Lands on the button itself (the [IconButton], or the pill's button).
  final Key key;
  final String tooltip;
  final VoidCallback? onPressed;
  final String? label;
  final bool active;
  final bool busy;

  /// Interest only: the other labels this action can show (for example
  /// after a toggle). The pill stays a labelled pill only while the longest
  /// of them fits, so the button keeps its shape when tapped; otherwise it
  /// is a round heart button with the label as its tooltip.
  final List<String> fitLabels;
}

/// The heart in the photo's top-right corner.
class ProfileCardFavourite {
  const ProfileCardFavourite({
    required this.key,
    required this.tooltip,
    required this.onPressed,
    this.active = false,
  });

  /// Lands on the [IconButton].
  final Key key;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool active;
}

/// A short line under the photo (city, date, a tag).
class ProfileCardDetail {
  const ProfileCardDetail(
    this.text, {
    this.color,
    this.emphasis = false,
    this.maxLines = 2,
  });

  final String text;
  final Color? color;
  final bool emphasis;
  final int maxLines;
}

/// Sizes of [ProfileCard]. [height] equals the height a card renders at for
/// the same configuration, so a strip can reserve it up front.
abstract final class ProfileCardMetrics {
  static const photoAspect = .95;
  static const border = 1.0;

  /// Space between the card edge and the photo: the border only, so the
  /// photo is flush with the card's top and both sides.
  static const inset = border;
  static const radius = 22.0;

  /// The photo's top corners follow the card's corner, inside the border.
  static const photoTopRadius = radius - border;

  /// The photo's bottom corners, when something sits under the photo.
  static const photoRadius = 18.0;

  /// Smallest comfortable tap target, and the circle drawn inside it.
  static const tap = 48.0;
  static const visual = 42.0;

  static const detailsTop = 8.0;
  static const detailsBottom = 4.0;
  static const detailsGap = 2.0;
  static const detailsSide = 12.0;
  static const actionsTop = 6.0;

  /// Side padding of the action row (the buttons spread evenly inside it).
  /// Three 48 px buttons fit on one line of a 2-column grid cell on a
  /// 360 dp phone (154 px): 154 - 2 - 2 * 2 = 148.
  static const actionSide = 2.0;

  /// Extra space before the Interest pill, so it does not touch the card's
  /// start edge.
  static const interestStart = 8.0;

  /// Space under the last detail line or action row.
  static const bottomPadding = 8.0;

  static TextStyle titleStyle() =>
      Styles.quicksand16Bold.copyWith(color: ProfileCardTokens.text);

  static TextStyle detailStyle(ProfileCardDetail detail) {
    final base = detail.emphasis
        ? Styles.quicksand12Bold
        : Styles.quicksand12Medium;
    return base.copyWith(color: detail.color ?? ProfileCardTokens.muted);
  }

  /// The photo's height for a card [width] wide.
  static double photoHeight(double width, [double aspect = photoAspect]) =>
      (width - 2 * inset) / aspect;

  /// How many 48 px buttons fit on one line of a card [width] wide.
  static int buttonsPerRow(double width) =>
      (((width - 2 * inset - 2 * actionSide) + .001) / tap).floor().clamp(
        1,
        1 << 20,
      );

  /// The height of the action row: 0 without actions (unless [reserve]),
  /// otherwise one 48 px line (the buttons never wrap).
  static double actionRowHeight(
    double width, {
    required int actionCount,
    bool interest = false,
    bool reserve = false,
  }) {
    if (actionCount == 0) return reserve ? tap : 0;
    return tap;
  }

  /// The height of each detail at [width], at the current text scale.
  static List<double> detailHeights(
    BuildContext context,
    double width,
    List<ProfileCardDetail> details,
  ) {
    final maxWidth = (width - 2 * inset - 2 * detailsSide).clamp(0.0, 1e9);
    final base = DefaultTextStyle.of(context).style;
    final direction = Directionality.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    return [
      for (final detail in details)
        () {
          final painter = TextPainter(
            text: TextSpan(
              text: detail.text,
              style: base.merge(detailStyle(detail)),
            ),
            textDirection: direction,
            textScaler: scaler,
            maxLines: detail.maxLines,
            ellipsis: '…',
          )..layout(maxWidth: maxWidth);
          final height = painter.height;
          painter.dispose();
          return height;
        }(),
    ];
  }

  /// Everything under the photo for the measured [detailHeights] and the
  /// action configuration.
  static double belowPhoto(
    double width, {
    required List<double> detailHeights,
    int actionCount = 0,
    bool interest = false,
    bool reserveActionRow = false,
  }) {
    var below = 0.0;
    if (detailHeights.isNotEmpty) {
      below +=
          detailsTop +
          detailHeights.fold<double>(0, (a, b) => a + b) +
          detailsGap * (detailHeights.length - 1) +
          detailsBottom;
    }
    final row = actionRowHeight(
      width,
      actionCount: actionCount,
      interest: interest,
      reserve: reserveActionRow,
    );
    if (row > 0) below += (detailHeights.isEmpty ? actionsTop : 0) + row;
    if (below > 0) below += bottomPadding;
    return below;
  }

  /// The card's height at [width] and the current text scale. Pass the
  /// number of [actionCount] buttons ([interest] when one is the interest
  /// pill) and the same [details] the card shows.
  static double height(
    BuildContext context, {
    required double width,
    int actionCount = 0,
    bool interest = false,
    List<ProfileCardDetail> details = const [],
    bool reserveActionRow = false,
    double photoAspectRatio = photoAspect,
  }) =>
      2 * inset +
      photoHeight(width, photoAspectRatio) +
      belowPhoto(
        width,
        detailHeights: detailHeights(context, width, details),
        actionCount: actionCount,
        interest: interest,
        reserveActionRow: reserveActionRow,
      );
}

/// A member card: a near-square photo with the Online pill, a heart and the
/// name (with a verified badge) laid over it, optional detail lines, and a
/// row of round or pill buttons. Only what is passed in is drawn.
///
/// The card's own height never depends on a `LayoutBuilder` (only the
/// title and the interest row use one, under fixed heights), so it works
/// inside an `IntrinsicHeight` row. Give it a [width] in a horizontal strip (height:
/// [ProfileCardMetrics.height]) or let a grid cell size it.
///
/// Without actions and with [onOpen], the whole card is the tap target;
/// otherwise the photo is.
class ProfileCard extends StatelessWidget {
  const ProfileCard({
    required this.name,
    required this.title,
    this.age,
    this.displayName,
    this.photoUrl,
    this.verified = false,
    this.online = false,
    this.onOpen,
    this.openLabel,
    this.favourite,
    this.actions = const [],
    this.details = const [],
    this.width,
    this.reserveActionRow = false,
    this.photoAspectRatio = ProfileCardMetrics.photoAspect,
    super.key,
  });

  /// The member's name (initial shown while the photo loads or is missing).
  final String name;

  /// The whole line, such as "Aadhya Nair, 27": the screen reader label and
  /// the default "Open <title>".
  final String title;

  /// Shown after the name on the photo (", 27") and never cut off: only the
  /// name is ellipsized. Null shows [displayName] (or [name]) alone.
  final int? age;

  /// The name drawn over the photo; defaults to [name]. Pass it when the
  /// shown name differs from [name] (for example a fallback for a blank one).
  final String? displayName;
  final String? photoUrl;
  final bool verified;
  final bool online;

  /// Opens the profile. Null when there is nothing to open.
  final VoidCallback? onOpen;

  /// Screen reader label of the open target; defaults to "Open <title>".
  final String? openLabel;
  final ProfileCardFavourite? favourite;
  final List<ProfileCardAction> actions;
  final List<ProfileCardDetail> details;

  /// A fixed card width (horizontal strips); null fills the parent.
  final double? width;

  /// Keeps the action row's height when there are no actions, so cards of a
  /// strip stay the same height.
  final bool reserveActionRow;
  final double photoAspectRatio;

  bool get _wholeCard => actions.isEmpty && onOpen != null;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final sorted = [...actions]
      ..sort((a, b) => a.kind.index.compareTo(b.kind.index));
    final hasActions = sorted.isNotEmpty || reserveActionRow;
    final hasBelow = details.isNotEmpty || hasActions;
    final content = Padding(
      padding: const EdgeInsets.all(ProfileCardMetrics.inset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _photo(text, hasBelow),
          if (details.isNotEmpty) _details(),
          if (hasActions)
            Padding(
              padding: EdgeInsets.fromLTRB(
                ProfileCardMetrics.actionSide,
                details.isEmpty ? ProfileCardMetrics.actionsTop : 0,
                ProfileCardMetrics.actionSide,
                0,
              ),
              child: _actionRow(sorted),
            ),
          if (hasBelow)
            const SizedBox(height: ProfileCardMetrics.bottomPadding),
        ],
      ),
    );
    final radius = BorderRadius.circular(ProfileCardMetrics.radius);
    final glass = Ink(
      decoration: const BoxDecoration(gradient: Glass.fill),
      child: content,
    );
    // The glow sits outside the Material, which would clip it.
    final card = DecoratedBox(
      decoration: BoxDecoration(borderRadius: radius, boxShadow: Glass.glow()),
      child: Material(
        color: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: const BorderSide(color: Glass.borderStrong),
        ),
        child: _wholeCard
            ? InkWell(onTap: onOpen, excludeFromSemantics: true, child: glass)
            : glass,
      ),
    );
    final width = this.width;
    return width == null ? card : SizedBox(width: width, child: card);
  }

  Widget _photo(AppText text, bool hasBelow) {
    final image = Stack(
      fit: StackFit.expand,
      children: [
        MemberPhoto(
          name: name,
          photoUrl: photoUrl,
          alignment: ProfileCardTokens.photoAlignment,
        ),
        const SkeletonIgnore(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x00000000),
                  Color(0x00000000),
                  Color(0xCC000000),
                ],
                stops: [0, .45, 1],
              ),
            ),
          ),
        ),
      ],
    );
    final openable = _wholeCard
        ? image
        : GestureDetector(onTap: onOpen, child: image);
    final favourite = this.favourite;
    return ClipRRect(
      borderRadius: BorderRadius.vertical(
        top: const Radius.circular(ProfileCardMetrics.photoTopRadius),
        bottom: Radius.circular(
          hasBelow
              ? ProfileCardMetrics.photoRadius
              : ProfileCardMetrics.photoTopRadius,
        ),
      ),
      child: AspectRatio(
        aspectRatio: photoAspectRatio,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Semantics(
              button: onOpen != null,
              // "Open <name>" only when the photo opens something.
              label:
                  openLabel ??
                  (onOpen != null
                      ? text.discoveryExploreOpenProfile(title)
                      : title),
              onTap: onOpen,
              excludeSemantics: true,
              child: openable,
            ),
            Positioned(
              top: 3,
              left: 8,
              right: 2,
              child: Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: online
                          ? IgnorePointer(
                              child: _OnlinePill(
                                label: text.discoveryOnlineBadge,
                              ),
                            )
                          : const SizedBox(height: ProfileCardMetrics.tap),
                    ),
                  ),
                  if (favourite != null) _HeartButton(favourite: favourite),
                ],
              ),
            ),
            Positioned(
              left: 12,
              right: 12,
              bottom: 10,
              child: IgnorePointer(child: _title(text)),
            ),
          ],
        ),
      ),
    );
  }

  /// The name (ellipsized when it is long) followed by ", age" and the
  /// verified badge. The age and badge are never cut off: when they do not
  /// fit in 70% of the line (very large text) they scale down together.
  Widget _title(AppText text) => LayoutBuilder(
    builder: (context, box) => Row(
      children: [
        Flexible(
          child: Text(
            displayName ?? (age == null ? title : name),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            // Hugs the ellipsized text, so ", age" follows the "…" with
            // no gap.
            textWidthBasis: TextWidthBasis.longestLine,
            style: ProfileCardMetrics.titleStyle(),
          ),
        ),
        if (age != null || verified)
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth * .7),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (age != null)
                    Text(
                      ', $age',
                      maxLines: 1,
                      softWrap: false,
                      style: ProfileCardMetrics.titleStyle(),
                    ),
                  if (verified) ...[
                    const SizedBox(width: 6),
                    Icon(
                      Icons.verified_rounded,
                      size: 18,
                      color: ProfileCardTokens.verified,
                      semanticLabel: text.discoveryOnlineVerified,
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    ),
  );

  Widget _details() => Padding(
    padding: const EdgeInsets.fromLTRB(
      ProfileCardMetrics.detailsSide,
      ProfileCardMetrics.detailsTop,
      ProfileCardMetrics.detailsSide,
      ProfileCardMetrics.detailsBottom,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < details.length; i++) ...[
          if (i > 0) const SizedBox(height: ProfileCardMetrics.detailsGap),
          Text(
            details[i].text,
            maxLines: details[i].maxLines,
            overflow: TextOverflow.ellipsis,
            style: ProfileCardMetrics.detailStyle(details[i]),
          ),
        ],
      ],
    ),
  );

  Widget _actionRow(List<ProfileCardAction> sorted) {
    if (sorted.isEmpty) return const SizedBox(height: ProfileCardMetrics.tap);
    final interest = sorted
        .where((a) => a.kind == ProfileCardActionKind.interest)
        .firstOrNull;
    if (interest != null) {
      final others = [
        for (final action in sorted)
          if (action != interest) _RoundButton(action: action),
      ];
      // The fixed height answers the grid's intrinsic-height question, so
      // the LayoutBuilder below is never asked for it. The pill keeps a
      // margin from the card's start edge (the round buttons have their own
      // inner space).
      return Container(
        height: ProfileCardMetrics.tap,
        padding: const EdgeInsetsDirectional.only(
          start: ProfileCardMetrics.interestStart,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final room =
                constraints.maxWidth - others.length * ProfileCardMetrics.tap;
            // The full pill, then the label alone, then a round heart: the
            // label is never clipped.
            for (final icon in const [true, false]) {
              if (room >= _InterestPill.widthFor(context, interest, icon)) {
                return Row(
                  children: [
                    Expanded(
                      child: _InterestPill(action: interest, showIcon: icon),
                    ),
                    ...others,
                  ],
                );
              }
            }
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _InterestRound(action: interest),
                ...others,
              ],
            );
          },
        ),
      );
    }
    // Three round buttons already spread across the row. One or two would
    // leave a gap, so they share the whole row as equal buttons.
    if (sorted.length < 3) return _FilledActions(actions: sorted);
    // One line always: round buttons where they fit, else the equal-width
    // buttons (icons only when narrow). A wrapped second line would make
    // this card taller than its neighbours. The fixed height answers the
    // grid's intrinsic-height question.
    return SizedBox(
      height: ProfileCardMetrics.tap,
      child: LayoutBuilder(
        builder: (context, constraints) =>
            constraints.maxWidth >= sorted.length * ProfileCardMetrics.tap
            ? Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final action in sorted) _RoundButton(action: action),
                ],
              )
            : _FilledActions(actions: sorted),
      ),
    );
  }
}

ButtonStyle _roundStyle() => IconButton.styleFrom(
  minimumSize: const Size.square(ProfileCardMetrics.tap),
  fixedSize: const Size.square(ProfileCardMetrics.tap),
  padding: EdgeInsets.zero,
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  foregroundColor: ProfileCardTokens.text,
  disabledForegroundColor: ProfileCardTokens.text,
);

/// Measured one-line label widths: every card in a list measures the same few
/// labels ("Video", "Chat", "Like") on every build, so a new row of cards
/// lays out text once instead of several times per card.
final _labelWidths = <(String, TextStyle, TextScaler, TextDirection), double>{};

/// The width of [label] on one line in [style] (merged onto the ambient text
/// style), at the current text scale and direction.
double _labelWidth(BuildContext context, String label, TextStyle style) {
  final merged = DefaultTextStyle.of(context).style.merge(style);
  final scaler = MediaQuery.textScalerOf(context);
  final direction = Directionality.of(context);
  final key = (label, merged, scaler, direction);
  final known = _labelWidths[key];
  if (known != null) return known;
  final painter = TextPainter(
    text: TextSpan(text: label, style: merged),
    textDirection: direction,
    textScaler: scaler,
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  // A handful of labels in practice; the cap only guards against misuse.
  if (_labelWidths.length >= 256) _labelWidths.clear();
  return _labelWidths[key] = width;
}

Widget _dimmed(bool dim, Widget child) =>
    dim ? Opacity(opacity: .45, child: child) : child;

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) => const SizedBox.square(
    dimension: 18,
    child: CircularProgressIndicator(
      strokeWidth: 2,
      color: ProfileCardTokens.text,
    ),
  );
}

class _OnlinePill extends StatelessWidget {
  const _OnlinePill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: ProfileCardTokens.pillScrim,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SkeletonBone(
            radius: 0,
            child: SizedBox.square(
              dimension: 8,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: ProfileCardTokens.online,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Styles.quicksand12Medium.copyWith(
                color: ProfileCardTokens.text,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _HeartButton extends StatelessWidget {
  const _HeartButton({required this.favourite});

  final ProfileCardFavourite favourite;

  @override
  Widget build(BuildContext context) {
    final active = favourite.active;
    return _dimmed(
      favourite.onPressed == null,
      IconButton(
        key: favourite.key,
        onPressed: favourite.onPressed,
        tooltip: favourite.tooltip,
        style: _roundStyle(),
        icon: DecoratedBox(
          decoration: const BoxDecoration(
            color: ProfileCardTokens.scrim,
            shape: BoxShape.circle,
          ),
          child: SizedBox.square(
            dimension: ProfileCardMetrics.visual,
            child: Icon(
              active ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              size: 24,
              color: active ? ProfileCardTokens.heart : ProfileCardTokens.text,
            ),
          ),
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.action});

  final ProfileCardAction action;

  static IconData _icon(ProfileCardActionKind kind) => switch (kind) {
    ProfileCardActionKind.video => Icons.videocam_rounded,
    ProfileCardActionKind.audio => Icons.call_outlined,
    _ => LucideIcons.messageCircle,
  };

  @override
  Widget build(BuildContext context) {
    final video = action.kind == ProfileCardActionKind.video;
    final disabled = action.onPressed == null;
    return _dimmed(
      disabled && !action.busy,
      IconButton(
        key: action.key,
        onPressed: action.busy ? null : action.onPressed,
        tooltip: action.tooltip,
        style: _roundStyle(),
        icon: SkeletonBone(
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: video ? ProfileCardTokens.videoGradient : null,
              border: video
                  ? null
                  : Border.all(color: ProfileCardTokens.outline),
            ),
            child: SizedBox.square(
              dimension: ProfileCardMetrics.visual,
              child: Center(
                child: action.busy
                    ? const _Spinner()
                    : Icon(_icon(action.kind), size: 21),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One or two actions sharing the whole row as equal-width buttons: the
/// first (video, else audio, else chat) in the brand gradient, the others
/// outlined. The labels drop away together, leaving icons, when they would
/// not fit.
class _FilledActions extends StatelessWidget {
  const _FilledActions({required this.actions});

  final List<ProfileCardAction> actions;

  static const _gap = 8.0;

  static String _label(ProfileCardActionKind kind) => switch (kind) {
    ProfileCardActionKind.video => appText.discoveryOnlineActionVideo,
    ProfileCardActionKind.audio => appText.discoveryOnlineActionAudio,
    _ => appText.discoveryOnlineActionChat,
  };

  @override
  Widget build(BuildContext context) => SizedBox(
    height: ProfileCardMetrics.tap,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final each =
            (constraints.maxWidth - _gap * (actions.length - 1)) /
            actions.length;
        final showLabels = actions.every(
          (action) =>
              each >= _LabelButton.widthFor(context, _label(action.kind)),
        );
        return Row(
          children: [
            for (var i = 0; i < actions.length; i++) ...[
              if (i > 0) const SizedBox(width: _gap),
              Expanded(
                child: _LabelButton(
                  action: actions[i],
                  label: _label(actions[i].kind),
                  primary: i == 0,
                  showLabel: showLabels,
                ),
              ),
            ],
          ],
        );
      },
    ),
  );
}

class _LabelButton extends StatelessWidget {
  const _LabelButton({
    required this.action,
    required this.label,
    required this.primary,
    required this.showLabel,
  });

  final ProfileCardAction action;
  final String label;
  final bool primary;
  final bool showLabel;

  static const _sidePadding = 10.0;
  static const _iconOnlyPadding = 4.0;
  static const _icon = 18.0;
  static const _iconGap = 6.0;

  static TextStyle get _labelStyle =>
      Styles.quicksand13Bold.copyWith(color: ProfileCardTokens.text);

  /// The width a button needs to show [label] with its icon in full.
  static double widthFor(BuildContext context, String label) =>
      2 * _sidePadding +
      _icon +
      _iconGap +
      _labelWidth(context, label, _labelStyle) +
      2 +
      4;

  @override
  Widget build(BuildContext context) {
    final disabled = action.onPressed == null;
    return _dimmed(
      disabled && !action.busy,
      Tooltip(
        message: action.tooltip,
        child: SkeletonBone(
          child: DecoratedBox(
            decoration: ShapeDecoration(
              gradient: primary ? ProfileCardTokens.videoGradient : null,
              shape: StadiumBorder(
                side: primary
                    ? BorderSide.none
                    : const BorderSide(color: ProfileCardTokens.outline),
              ),
            ),
            child: TextButton(
              key: action.key,
              onPressed: action.busy ? null : action.onPressed,
              style: TextButton.styleFrom(
                minimumSize: const Size(0, ProfileCardMetrics.visual),
                fixedSize: const Size.fromHeight(ProfileCardMetrics.visual),
                // Icons only on a narrow row: a smaller side padding keeps
                // three buttons inside a 2-column grid cell.
                padding: EdgeInsets.symmetric(
                  horizontal: showLabel ? _sidePadding : _iconOnlyPadding,
                ),
                foregroundColor: ProfileCardTokens.text,
                disabledForegroundColor: ProfileCardTokens.text,
                shape: const StadiumBorder(),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (action.busy)
                    const _Spinner()
                  else
                    Icon(_RoundButton._icon(action.kind), size: _icon),
                  if (showLabel) ...[
                    const SizedBox(width: _iconGap),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        softWrap: false,
                        style: _labelStyle,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The interest action on a card too narrow for the labelled pill: a round
/// heart button in the same style as the other actions, with the label as
/// its tooltip and accessible name.
class _InterestRound extends StatelessWidget {
  const _InterestRound({required this.action});

  final ProfileCardAction action;

  @override
  Widget build(BuildContext context) {
    final active = action.active;
    final color = active ? ProfileCardTokens.heart : ProfileCardTokens.text;
    final disabled = action.onPressed == null;
    return _dimmed(
      disabled && !action.busy,
      IconButton(
        key: action.key,
        onPressed: action.busy ? null : action.onPressed,
        tooltip: action.label ?? action.tooltip,
        style: _roundStyle(),
        icon: SkeletonBone(
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active ? Palette.pink.withValues(alpha: .15) : null,
              border: Border.all(
                color: active
                    ? ProfileCardTokens.heart
                    : ProfileCardTokens.outline,
              ),
            ),
            child: SizedBox.square(
              dimension: ProfileCardMetrics.visual,
              child: Center(
                child: action.busy
                    ? const _Spinner()
                    : Icon(
                        active
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 21,
                        color: color,
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InterestPill extends StatelessWidget {
  const _InterestPill({required this.action, this.showIcon = true});

  final ProfileCardAction action;

  /// False on a card too narrow for the heart and the label together.
  final bool showIcon;

  static const _sidePadding = 10.0;
  static const _icon = 18.0;
  static const _iconGap = 6.0;

  static TextStyle _labelStyle(Color color) =>
      Styles.quicksand13Bold.copyWith(color: color);

  /// The width the pill needs to show its longest label in full, with or
  /// without the heart [icon].
  static double widthFor(
    BuildContext context,
    ProfileCardAction action,
    bool icon,
  ) {
    final labels = {action.label ?? action.tooltip, ...action.fitLabels};
    var widest = 0.0;
    for (final label in labels) {
      final width = _labelWidth(
        context,
        label,
        _labelStyle(ProfileCardTokens.text),
      );
      if (width > widest) widest = width;
    }
    // Padding, icon, gap, label, the 1px border on each side and a little
    // slack for rounding.
    return 2 * _sidePadding + (icon ? _icon + _iconGap : 0) + widest + 2 + 4;
  }

  @override
  Widget build(BuildContext context) {
    final active = action.active;
    final color = active ? ProfileCardTokens.heart : ProfileCardTokens.text;
    final disabled = action.onPressed == null;
    return _dimmed(
      disabled && !action.busy,
      SkeletonBone(
        child: OutlinedButton(
          key: action.key,
          onPressed: action.busy ? null : action.onPressed,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, ProfileCardMetrics.visual),
            fixedSize: const Size.fromHeight(ProfileCardMetrics.visual),
            padding: const EdgeInsets.symmetric(horizontal: _sidePadding),
            foregroundColor: color,
            disabledForegroundColor: color,
            backgroundColor: active
                ? Palette.pink.withValues(alpha: .15)
                : null,
            side: BorderSide(
              color: active
                  ? ProfileCardTokens.heart
                  : ProfileCardTokens.outline,
            ),
            shape: const StadiumBorder(),
            tapTargetSize: MaterialTapTargetSize.padded,
          ),
          child: Tooltip(
            message: action.tooltip,
            // The visible label already names the button.
            excludeFromSemantics: true,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // The spinner takes the heart's place, or the label's when
                // there is no room for both.
                if (showIcon) ...[
                  if (action.busy)
                    const _Spinner()
                  else
                    Icon(
                      active
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      size: _icon,
                    ),
                  const SizedBox(width: _iconGap),
                ],
                if (showIcon || !action.busy)
                  Flexible(
                    child: Text(
                      action.label ?? action.tooltip,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      softWrap: false,
                      style: _labelStyle(color),
                    ),
                  )
                else
                  const _Spinner(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
