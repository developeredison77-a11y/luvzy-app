import 'package:flutter/material.dart';

import '../../../../shared/style/app_colors.dart';
import '../../../../shared/style/palette.dart';
import '../../../../shared/style/text_styles.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/member_avatar.dart';

/// A member in a list: avatar, title, a detail line, an optional tag and
/// action. Tapping the row opens the profile.
class MemberRow extends StatelessWidget {
  const MemberRow({
    required this.name,
    required this.title,
    required this.onTap,
    this.photoUrl,
    this.detail,
    this.tag,
    this.tagColor = Palette.violet,
    this.action,
    this.semanticsLabel,
    super.key,
  });

  final String name;
  final String title;
  final String? photoUrl;
  final String? detail;
  final String? tag;
  final Color tagColor;
  final Widget? action;
  final VoidCallback onTap;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final detail = this.detail;
    final tag = this.tag;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        button: true,
        label: semanticsLabel ?? title,
        excludeSemantics: semanticsLabel != null && action == null,
        child: AppCard(
          onTap: onTap,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              MemberAvatar(name: name, photoUrl: photoUrl, size: 49),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Styles.quicksand14Bold,
                    ),
                    if (detail != null && detail.isNotEmpty)
                      Text(
                        detail,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Styles.quicksand11.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                    if (tag != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        tag,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Styles.quicksand11Bold.copyWith(color: tagColor),
                      ),
                    ],
                  ],
                ),
              ),
              if (action case final widget?) widget,
              Icon(Icons.chevron_right, color: colors.textDim),
            ],
          ),
        ),
      ),
    );
  }
}
