import 'package:flutter/material.dart';

import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/member_avatar.dart';

/// One member in the stories rail: the photo in a gradient ring (grey once
/// every story was seen) with the name below.
class StoryRingTile extends StatelessWidget {
  const StoryRingTile({
    required this.label,
    required this.memberName,
    required this.onTap,
    this.photoUrl,
    this.viewed = false,
    super.key,
  });

  /// Shown under the ring.
  final String label;

  /// Whose photo (and initial) the ring holds.
  final String memberName;
  final String? photoUrl;
  final bool viewed;
  final VoidCallback onTap;

  static const width = 78.0;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return SizedBox(
      width: width,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Column(
            children: [
              Container(
                width: 62,
                height: 62,
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: viewed ? null : Palette.gradient,
                  color: viewed ? colors.surfaceHigh : null,
                ),
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colors.background,
                  ),
                  child: MemberAvatar(
                    name: memberName,
                    photoUrl: photoUrl,
                    size: 54,
                  ),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Styles.quicksand11.copyWith(color: colors.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
