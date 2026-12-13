import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../../../shared/widgets/rating_stars.dart';
import '../../../domain/entities/host_rating.dart';
import '../format/rating_format.dart';

/// One rating: who gave it, the stars, the comment, and the call it was for.
class RatingTile extends StatelessWidget {
  const RatingTile({required this.rating, this.now, super.key});

  final HostRating rating;

  /// The clock for the relative date (tests pin it); defaults to now.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final name = rating.raterName ?? l10n.callsMemberFallback;
    final comment = rating.comment;
    final at = rating.createdAt;
    final type = rating.callType == 'audio'
        ? l10n.callsSummaryTypeAudio
        : l10n.callsSummaryTypeVideo;
    final meta = [
      l10n.ratingsCallMeta(type, ratingDurationLabel(rating.durationSeconds)),
      if (at != null) ratingTimeLabel(at, now ?? DateTime.now()),
    ].join(' · ');
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Semantics(
        container: true,
        label: l10n.ratingsRowLabel(name, rating.stars),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MemberAvatar(name: name, photoUrl: rating.raterPhoto, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Styles.quicksand14Bold.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      RatingStars(value: rating.stars.toDouble(), size: 15),
                    ],
                  ),
                  if (comment != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      comment,
                      style: Styles.quicksand13.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    meta,
                    style: Styles.quicksand11.copyWith(color: colors.textMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
