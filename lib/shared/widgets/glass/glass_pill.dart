import 'package:flutter/material.dart';

import '../../../core/text/text.dart';
import '../../style/app_colors.dart';
import '../../style/glass.dart';
import '../../style/palette.dart';
import '../../style/text_styles.dart';
import '../busy_spinner.dart';
import '../page_skeleton.dart';

/// Height of a glass action pill.
const glassPillHeight = 52.0;

/// An action pill. [primary] is the brand gradient with a glow; otherwise it
/// is outlined on a dark translucent fill. Disabled (dimmed) when [onPressed]
/// is null; while [busy] it keeps its size, shows a spinner and ignores taps.
class GlassPill extends StatelessWidget {
  const GlassPill({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.primary = false,
    this.busy = false,
    super.key,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool primary;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final enabled = onPressed != null && !busy;
    final style = Styles.quicksand15Bold.copyWith(
      color: primary ? Palette.white : colors.textPrimary,
    );
    final content = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 22, color: Palette.white),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: style,
          ),
        ),
      ],
    );
    return Semantics(
      button: true,
      enabled: enabled,
      // A busy pill says it is loading, as GradientButton does.
      label: busy ? '$label, ${appText.commonLoading}' : null,
      excludeSemantics: busy,
      child: AnimatedOpacity(
        opacity: onPressed == null ? .5 : 1,
        duration: const Duration(milliseconds: 180),
        // The glow sits outside the Material, which clips its ink.
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Glass.pillRadius),
            boxShadow: primary && !inPageSkeleton(context)
                ? Glass.buttonGlow
                : null,
          ),
          child: SkeletonBone(
            radius: Glass.pillRadius,
            child: Material(
              color: Colors.transparent,
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: enabled ? onPressed : null,
                customBorder: const StadiumBorder(),
                child: Ink(
                  decoration: BoxDecoration(
                    gradient: primary ? Palette.gradient : null,
                    color: primary ? null : Glass.pillFill,
                    borderRadius: BorderRadius.circular(Glass.pillRadius),
                    border: primary
                        ? null
                        : Border.all(color: Glass.borderStrong),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: glassPillHeight - 16,
                    ),
                    child: Center(
                      child: busy
                          ? Stack(
                              alignment: Alignment.center,
                              children: [
                                Opacity(opacity: 0, child: content),
                                const BusySpinner(),
                              ],
                            )
                          : content,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Two equal columns of [children]; an odd last one stays half width at the
/// start. With large text one column keeps every label readable.
class GlassPillGrid extends StatelessWidget {
  const GlassPillGrid({required this.children, super.key});

  final List<Widget> children;

  static const gap = 12.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      // One column when the text is large or a half-width cell is too narrow
      // for a label at this text size (e.g. 320 dp with slightly larger text).
      final scaler = MediaQuery.textScalerOf(context);
      final half = (box.maxWidth - gap) / 2;
      final large = scaler.scale(15) > 20 || half < scaler.scale(120);
      final columns = large ? 1 : 2;
      final width = (box.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}

/// A label (an interest, a tag) as a translucent rounded pill.
class GlassTagPill extends StatelessWidget {
  const GlassTagPill(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => SkeletonBone(
    radius: Glass.pillRadius,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Glass.pillFill,
        borderRadius: BorderRadius.circular(Glass.pillRadius),
        border: Border.all(color: Glass.borderStrong),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        child: Text(
          label,
          style: Styles.quicksand15Medium.copyWith(
            color: AppColors.of(context).textPrimary,
          ),
        ),
      ),
    ),
  );
}
