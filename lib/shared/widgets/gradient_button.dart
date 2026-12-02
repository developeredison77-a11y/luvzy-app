import 'package:flutter/material.dart';

import '../style/app_colors.dart';
import '../style/app_dimens.dart';
import '../style/palette.dart';
import '../style/text_styles.dart';

/// The primary action: brand gradient, white label. Disabled (dimmed) when
/// [onPressed] is null.
class GradientButton extends StatelessWidget {
  const GradientButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.compact = false,
    this.busy = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool compact;

  /// Shows a spinner instead of the icon and ignores taps.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    return Semantics(
      button: true,
      enabled: enabled,
      child: Opacity(
        opacity: onPressed == null ? .5 : 1,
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
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
                  children: [
                    if (busy) ...[
                      const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Palette.white,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ] else if (icon != null) ...[
                      Icon(icon, size: 18, color: Palette.white),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: Styles.quicksand15Bold.copyWith(
                          color: Palette.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The secondary action: outlined, theme text color.
class AppOutlineButton extends StatelessWidget {
  const AppOutlineButton({
    required this.label,
    required this.onPressed,
    this.icon,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final style = OutlinedButton.styleFrom(
      minimumSize: const Size(0, AppDimens.minTapTarget),
      foregroundColor: colors.textPrimary,
      side: BorderSide(color: colors.fieldBorder),
      textStyle: Styles.quicksand14SemiBold,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppDimens.fieldRadius),
      ),
    );
    final icon = this.icon;
    return icon == null
        ? OutlinedButton(onPressed: onPressed, style: style, child: Text(label))
        : OutlinedButton.icon(
            onPressed: onPressed,
            icon: Icon(icon, size: 18),
            label: Text(label),
            style: style,
          );
  }
}
