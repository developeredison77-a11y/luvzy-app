import 'package:flutter/material.dart';

import '../../core/text/text.dart';
import '../style/app_colors.dart';
import '../style/app_dimens.dart';
import '../style/palette.dart';

/// Number of stars in a rating.
const ratingStarCount = 5;

/// A read-only row of five stars filled up to [value] (0-5; a fraction fills
/// a star halfway from .25 to .75). Decorative: the caller labels the value
/// for screen readers.
class RatingStars extends StatelessWidget {
  const RatingStars({required this.value, this.size = 16, super.key});

  final double value;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 1; i <= ratingStarCount; i++)
            Icon(
              _icon(i),
              size: size,
              color: value > i - .75 ? Palette.gold : colors.textDim,
            ),
        ],
      ),
    );
  }

  IconData _icon(int index) {
    if (value >= index - .25) return Icons.star_rounded;
    if (value > index - .75) return Icons.star_half_rounded;
    return Icons.star_outline_rounded;
  }
}

/// Five tappable stars (each a 48 dp target) for choosing a rating of 1-5.
/// [value] 0 means nothing chosen. Disabled when [onChanged] is null.
class RatingStarsInput extends StatelessWidget {
  const RatingStarsInput({
    required this.value,
    required this.onChanged,
    super.key,
  });

  final int value;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final onChanged = this.onChanged;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 1; i <= ratingStarCount; i++)
          Semantics(
            button: true,
            enabled: onChanged != null,
            selected: value == i,
            label: appText.commonRatingStars(i),
            excludeSemantics: true,
            onTap: onChanged == null ? null : () => onChanged(i),
            child: SizedBox(
              key: ValueKey('rating-star-$i'),
              width: AppDimens.minTapTarget,
              height: AppDimens.minTapTarget,
              child: InkResponse(
                radius: AppDimens.minTapTarget / 2,
                onTap: onChanged == null ? null : () => onChanged(i),
                child: Icon(
                  i <= value ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: 36,
                  color: i <= value ? Palette.gold : colors.textDim,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
