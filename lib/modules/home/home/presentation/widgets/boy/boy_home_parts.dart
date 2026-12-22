import 'package:flutter/material.dart';

import '../../../../../../shared/style/glass.dart';
import '../../../../../../shared/style/text_styles.dart';
import '../../../../../../shared/widgets/gradient_button.dart';
import '../../../../../../shared/widgets/page_skeleton.dart';
import 'boy_home_tokens.dart';

/// The height of one line of [style] at the current text scale.
double boyLineHeight(BuildContext context, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(
      text: 'Ag',
      style: DefaultTextStyle.of(context).style.merge(style),
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final height = painter.height;
  painter.dispose();
  return height;
}

/// The width [text] takes on one line in [style] at the current text scale.
double boyTextWidth(BuildContext context, String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: DefaultTextStyle.of(context).style.merge(style),
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// Small letter-spaced accent label above a title, optionally led by a live
/// dot. Every eyebrow of the boy's Home uses this one style.
class BoyEyebrow extends StatelessWidget {
  const BoyEyebrow(this.text, {this.dot = false, super.key});

  final String text;
  final bool dot;

  static TextStyle get style => Styles.quicksandDynamic(
    size: 11.5,
    weight: FontWeight.w700,
    color: BoyHomeTokens.eyebrow,
    letterSpacing: 1.2,
  );

  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (dot) ...[
        const SkeletonBone(
          child: SizedBox.square(
            dimension: 8,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: BoyHomeTokens.online,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
      ],
      Flexible(child: Text(text, style: style)),
    ],
  );
}

/// The section title: an accessible header in the page's title style.
class BoyTitle extends StatelessWidget {
  const BoyTitle(this.text, {this.size = 24, this.maxLines, super.key});

  final String text;
  final double size;
  final int? maxLines;

  /// The title style at [size] (the skeletons size their bars with it).
  static TextStyle styleFor(double size) => Styles.quicksandDynamic(
    size: size,
    weight: FontWeight.w700,
    color: BoyHomeTokens.text,
    height: 1.15,
  );

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
      style: styleFor(size),
    ),
  );
}

/// Supporting copy under a title.
class BoyBody extends StatelessWidget {
  const BoyBody(this.text, {this.size = 14, super.key});

  final String text;
  final double size;

  /// The body style at [size] (the skeletons size their bars with it).
  static TextStyle styleFor(double size) => Styles.quicksandDynamic(
    size: size,
    weight: FontWeight.w500,
    color: BoyHomeTokens.muted,
    height: 1.35,
  );

  @override
  Widget build(BuildContext context) => Text(text, style: styleFor(size));
}

/// Eyebrow, title and body stacked at the top of a section.
class BoySectionHeader extends StatelessWidget {
  const BoySectionHeader({
    required this.eyebrow,
    required this.title,
    this.body,
    this.dot = false,
    this.leading,
    super.key,
  });

  final String? eyebrow;
  final String title;
  final String? body;
  final bool dot;

  /// An icon beside the title block (the Liked You heart).
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final eyebrow = this.eyebrow;
    final body = this.body;
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (eyebrow != null) ...[
          BoyEyebrow(eyebrow, dot: dot),
          const SizedBox(height: 4),
        ],
        BoyTitle(title),
        if (body != null) ...[const SizedBox(height: 6), BoyBody(body)],
      ],
    );
    final leading = this.leading;
    if (leading == null) return column;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(padding: const EdgeInsets.only(top: 1), child: leading),
        const SizedBox(width: 10),
        Expanded(child: column),
      ],
    );
  }
}

/// A rounded pill with a hairline border (the "N active now" count).
class BoyPill extends StatelessWidget {
  const BoyPill({required this.label, this.dotColor, super.key});

  final String label;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) => SkeletonBone(
    radius: Glass.pillRadius,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Glass.pillFill,
        borderRadius: BorderRadius.circular(Glass.pillRadius),
        border: Border.all(color: Glass.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dotColor != null) ...[
              SizedBox.square(
                dimension: 8,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                label,
                style: Styles.quicksand13Bold.copyWith(
                  color: BoyHomeTokens.text,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The row under a section header: a count pill on the left and a link on
/// the right; it wraps when there is not room for both.
class BoyPillRow extends StatelessWidget {
  const BoyPillRow({required this.pill, this.link, super.key});

  final Widget pill;
  final Widget? link;

  @override
  Widget build(BuildContext context) {
    final link = this.link;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 4,
      children: [pill, ?link],
    );
  }
}

/// "View all" link with a trailing arrow, 48 high.
class BoyLink extends StatelessWidget {
  const BoyLink({required this.label, required this.onPressed, super.key});

  final String label;

  /// Null disables the link (for example while a purchase runs).
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      foregroundColor: BoyHomeTokens.eyebrow,
      minimumSize: const Size(0, BoyHomeTokens.tap),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      textStyle: Styles.quicksand14Bold,
    ),
    iconAlignment: IconAlignment.end,
    icon: const Icon(Icons.arrow_forward_rounded, size: 18),
    label: Text(label),
  );
}

/// A bordered card panel (states: error and empty).
class BoyPanel extends StatelessWidget {
  const BoyPanel({
    required this.child,
    this.padding = const EdgeInsets.all(BoyHomeTokens.gapM),
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoyHomeTokens.cardDecoration(glow: true),
    child: child,
  );
}

/// The outlined secondary button of the boy's Home (48 high, grows with the
/// text, same radius as the gradient button).
class BoyOutlineButton extends StatelessWidget {
  const BoyOutlineButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    super.key,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  static const horizontalPadding = 12.0;

  @override
  Widget build(BuildContext context) => SkeletonBone(
    radius: 16,
    child: OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, BoyHomeTokens.tap),
        padding: const EdgeInsets.symmetric(horizontal: horizontalPadding),
        foregroundColor: BoyHomeTokens.text,
        side: const BorderSide(color: BoyHomeTokens.outline),
        textStyle: Styles.quicksand14SemiBold,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 6),
          Flexible(child: Text(label, textAlign: TextAlign.center)),
        ],
      ),
    ),
  );
}

/// A gradient primary button and an outlined secondary one: side by side
/// when both labels fit on one line at the current width and text size,
/// stacked otherwise. Both are at least 48 high and grow with the text.
class BoyButtonPair extends StatelessWidget {
  const BoyButtonPair({
    required this.primaryLabel,
    required this.primaryIcon,
    required this.onPrimary,
    required this.secondaryLabel,
    required this.secondaryIcon,
    required this.onSecondary,
    this.primaryBusy = false,
    super.key,
  });

  final String primaryLabel;
  final IconData primaryIcon;
  final VoidCallback? onPrimary;
  final bool primaryBusy;
  final String secondaryLabel;
  final IconData secondaryIcon;
  final VoidCallback? onSecondary;

  static const _gap = 8.0;
  static const _gradientPadding = 14.0;

  /// The primary button as the pair draws it.
  static Widget primaryButton({
    required String label,
    required IconData icon,
    required VoidCallback? onPressed,
    bool busy = false,
  }) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: BoyHomeTokens.tap),
    child: GradientButton(
      label: label,
      icon: icon,
      compact: true,
      busy: busy,
      onPressed: onPressed,
    ),
  );

  @override
  Widget build(BuildContext context) => arrange(
    primaryLabel: primaryLabel,
    secondaryLabel: secondaryLabel,
    primary: primaryButton(
      label: primaryLabel,
      icon: primaryIcon,
      busy: primaryBusy,
      onPressed: onPrimary,
    ),
    secondary: BoyOutlineButton(
      label: secondaryLabel,
      icon: secondaryIcon,
      onPressed: onSecondary,
    ),
  );

  /// Lays [primary] and [secondary] out as the pair does (side by side when
  /// both labels fit, else stacked). The skeleton arranges its bones with the
  /// same rule.
  static Widget arrange({
    required String primaryLabel,
    required String secondaryLabel,
    required Widget primary,
    required Widget secondary,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final primaryNeed =
            2 * _gradientPadding +
            26 +
            boyTextWidth(context, primaryLabel, Styles.quicksand15Bold) +
            2;
        final secondaryNeed =
            2 * BoyOutlineButton.horizontalPadding +
            24 +
            boyTextWidth(context, secondaryLabel, Styles.quicksand14SemiBold) +
            2;
        if (primaryNeed + secondaryNeed + _gap <= constraints.maxWidth) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: primaryNeed.ceil(), child: primary),
                const SizedBox(width: _gap),
                Expanded(flex: secondaryNeed.ceil(), child: secondary),
              ],
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            primary,
            const SizedBox(height: _gap),
            secondary,
          ],
        );
      },
    );
  }
}
