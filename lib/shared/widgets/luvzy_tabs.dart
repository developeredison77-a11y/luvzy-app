import 'package:flutter/material.dart';

import '../style/app_colors.dart';
import '../style/glass.dart';
import '../style/palette.dart';
import '../style/text_styles.dart';
import 'page_skeleton.dart';

/// One tab of a [LuvzyTabs] switcher.
class LuvzyTab<T> {
  const LuvzyTab({
    required this.value,
    required this.label,
    this.icon,
    this.key,
    this.semanticLabel,
  });

  final T value;
  final String label;

  /// Leading icon. Without one, the selected tab shows a check.
  final IconData? icon;

  /// Key of the tappable pill (for tests).
  final Key? key;

  /// Spoken label when it must differ from [label].
  final String? semanticLabel;
}

/// The LUVZY tab switcher: rounded pills, the selected one in the brand
/// gradient with a soft glow. [expand] gives equal-width pills in one row (2-4
/// short tabs); otherwise the pills size to their label and scroll sideways.
class LuvzyTabs<T> extends StatelessWidget {
  const LuvzyTabs({
    required this.items,
    required this.selected,
    required this.onSelected,
    this.expand = true,
    super.key,
  });

  final List<LuvzyTab<T>> items;
  final T selected;
  final ValueChanged<T> onSelected;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    Widget pill(LuvzyTab<T> item) => LuvzyTabPill(
      key: item.key,
      label: item.label,
      icon: item.icon,
      semanticLabel: item.semanticLabel,
      selected: item.value == selected,
      fit: expand,
      onTap: () => onSelected(item.value),
    );
    if (expand) {
      return Row(
        children: [
          for (final (index, item) in items.indexed) ...[
            if (index > 0) const SizedBox(width: 10),
            Expanded(child: pill(item)),
          ],
        ],
      );
    }
    // The trailing edge fades out so a row wider than the screen shows that
    // more tabs follow; the matching end padding lets the last pill scroll
    // fully clear of the fade.
    const fade = 28.0;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => LinearGradient(
        begin: rtl ? Alignment.centerRight : Alignment.centerLeft,
        end: rtl ? Alignment.centerLeft : Alignment.centerRight,
        stops: [
          0,
          bounds.width <= fade ? 0 : (bounds.width - fade) / bounds.width,
          1,
        ],
        colors: const [Colors.black, Colors.black, Colors.transparent],
      ).createShader(bounds),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        // The scroll view clips at its edges, so scrolling pills get a tighter
        // glow (see LuvzyTabPill.fit) that fades out inside this padding.
        padding: const EdgeInsetsDirectional.only(bottom: 12, end: fade),
        child: Row(
          children: [
            for (final (index, item) in items.indexed) ...[
              if (index > 0) const SizedBox(width: 10),
              pill(item),
            ],
          ],
        ),
      ),
    );
  }
}

/// A single tab pill. [key] sits on the tappable [InkWell].
class LuvzyTabPill extends StatelessWidget {
  const LuvzyTabPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.semanticLabel,
    this.fit = true,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final String? semanticLabel;

  /// Scale the label down to the width it is given (expanded tabs).
  final bool fit;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final radius = BorderRadius.circular(16);
    final foreground = selected ? Palette.white : colors.textPrimary;
    final shownIcon = icon ?? (selected ? Icons.check_rounded : null);
    Widget content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (shownIcon != null) ...[
          Icon(shownIcon, size: 18, color: foreground),
          const SizedBox(width: 6),
        ],
        Text(
          label,
          style: Styles.quicksandDynamic(
            size: 15,
            weight: selected ? FontWeight.w800 : FontWeight.w600,
            color: foreground,
          ),
        ),
      ],
    );
    if (fit) {
      content = FittedBox(fit: BoxFit.scaleDown, child: content);
    }
    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel,
      excludeSemantics: semanticLabel != null,
      child: SkeletonBone(
        radius: 16,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: selected ? Palette.gradient : null,
            color: selected ? null : Glass.pillFill,
            border: selected ? null : Border.all(color: Glass.border),
            boxShadow: selected && !inPageSkeleton(context)
                ? [
                    // Expanded tabs sit in an unclipped row and get the full
                    // glow; scrolling tabs a tighter one that ends within the
                    // scroll view's bottom padding.
                    fit
                        ? BoxShadow(
                            color: Palette.violet.withValues(alpha: .32),
                            blurRadius: 16,
                            spreadRadius: -4,
                            offset: const Offset(0, 6),
                          )
                        : BoxShadow(
                            color: Palette.violet.withValues(alpha: .32),
                            blurRadius: 8,
                            spreadRadius: -4,
                            offset: const Offset(0, 3),
                          ),
                  ]
                : null,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: radius,
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: fit ? 8 : 16,
                    vertical: 12,
                  ),
                  child: Center(widthFactor: fit ? null : 1, child: content),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
