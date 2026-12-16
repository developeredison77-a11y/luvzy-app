import 'package:flutter/material.dart';

import '../../core/text/text.dart';
import '../style/app_colors.dart';
import '../style/app_dimens.dart';
import '../style/glass.dart';
import '../style/palette.dart';
import '../style/text_styles.dart';
import 'busy_spinner.dart';
import 'page_skeleton.dart';

/// The primary action: brand gradient, white label. Disabled (dimmed) when
/// [onPressed] is null. While [busy] the button keeps its exact size, shows a
/// spinner (plus [busyLabel] when it fits), dims slightly and ignores taps.
class GradientButton extends StatelessWidget {
  const GradientButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.compact = false,
    this.busy = false,
    this.busyLabel,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool compact;

  /// Shows a spinner over the (invisible, still laid out) idle content and
  /// ignores taps.
  final bool busy;

  /// Optional text shown next to the spinner while [busy], when it fits.
  final String? busyLabel;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    final style = Styles.quicksand15Bold.copyWith(color: Palette.white);
    return Semantics(
      button: true,
      enabled: enabled,
      label: busy ? '$label, ${appText.commonLoading}' : null,
      excludeSemantics: busy,
      child: AnimatedOpacity(
        opacity: onPressed == null ? .5 : (busy ? .85 : 1),
        duration: const Duration(milliseconds: 180),
        // The glow sits outside the Material, which clips its ink.
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppDimens.buttonRadius),
            boxShadow: onPressed == null || inPageSkeleton(context)
                ? null
                : Glass.buttonGlow,
          ),
          // One solid bone while a page skeleton draws it.
          child: SkeletonBone(
            radius: AppDimens.buttonRadius,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: enabled ? onPressed : null,
                borderRadius: BorderRadius.circular(AppDimens.buttonRadius),
                child: Ink(
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 14 : 18,
                    vertical: compact ? 11 : 15,
                  ),
                  decoration: BoxDecoration(
                    gradient: Palette.gradient,
                    borderRadius: BorderRadius.circular(AppDimens.buttonRadius),
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: compact ? 0 : AppDimens.minTapTarget - 30,
                    ),
                    child: BusyContent(
                      busy: busy,
                      busyLabel: busyLabel,
                      style: style,
                      spinnerColor: Palette.white,
                      idle: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: compact
                            ? MainAxisSize.min
                            : MainAxisSize.max,
                        children: [
                          if (icon != null) ...[
                            Icon(icon, size: 18, color: Palette.white),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                            child: Text(
                              label,
                              textAlign: TextAlign.center,
                              style: style,
                            ),
                          ),
                        ],
                      ),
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

/// The secondary action: translucent glass fill, violet outline, theme text
/// color. While [busy] it keeps its
/// exact size, shows a spinner (plus [busyLabel] when it fits) and ignores
/// taps.
class AppOutlineButton extends StatelessWidget {
  const AppOutlineButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.busyLabel,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;
  final String? busyLabel;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textStyle = Styles.quicksand14SemiBold.copyWith(
      color: colors.textPrimary,
    );
    final style = OutlinedButton.styleFrom(
      minimumSize: const Size(0, AppDimens.minTapTarget),
      foregroundColor: colors.textPrimary,
      backgroundColor: Glass.pillFill,
      side: const BorderSide(color: Glass.borderStrong),
      textStyle: Styles.quicksand14SemiBold,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppDimens.fieldRadius),
      ),
    );
    final icon = this.icon;
    final button = SkeletonBone(
      radius: AppDimens.fieldRadius,
      child: OutlinedButton(
        onPressed: busy ? () {} : onPressed,
        style: style,
        child: BusyContent(
          busy: busy,
          busyLabel: busyLabel,
          style: textStyle,
          spinnerColor: colors.textPrimary,
          idle: icon == null
              ? Text(label)
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 18),
                    const SizedBox(width: 8),
                    Flexible(child: Text(label)),
                  ],
                ),
        ),
      ),
    );
    if (!busy) return button;
    // Busy: inert (taps swallowed), announced as loading, slightly dimmed.
    return Semantics(
      button: true,
      enabled: false,
      label: '$label, ${appText.commonLoading}',
      excludeSemantics: true,
      child: AbsorbPointer(
        child: AnimatedOpacity(
          opacity: .85,
          duration: const Duration(milliseconds: 180),
          child: button,
        ),
      ),
    );
  }
}
