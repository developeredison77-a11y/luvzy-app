import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../domain/entities/member_profile.dart';
import '../../../presentation/widgets/member_title.dart';

/// A member in the Explore grid.
class ExploreTile extends StatelessWidget {
  const ExploreTile({required this.member, required this.onTap, super.key});

  final MemberProfile member;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final title = memberTitle(l10n, member.name, member.age);
    return Semantics(
      button: true,
      label: l10n.discoveryExploreOpenProfile(title),
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            fit: StackFit.expand,
            children: [
              MemberPhoto(name: member.name, photoUrl: member.photoUrl),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00302050), Color(0xE6090B18)],
                  ),
                ),
              ),
              if (member.city.isNotEmpty)
                PositionedDirectional(
                  start: 10,
                  end: 8,
                  top: 10,
                  child: Align(
                    alignment: AlignmentDirectional.topStart,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xAA211839),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        child: Text(
                          member.city,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Styles.quicksand10.copyWith(
                            color: Palette.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              if (member.online)
                const PositionedDirectional(
                  end: 10,
                  top: 12,
                  child: SizedBox.square(
                    dimension: 10,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Palette.good,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
              PositionedDirectional(
                start: 12,
                end: 8,
                bottom: 12,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Styles.quicksand16Bold.copyWith(
                        color: Palette.white,
                      ),
                    ),
                    if (member.work.isNotEmpty)
                      Text(
                        member.work,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Styles.quicksand11.copyWith(
                          color: Palette.muted,
                        ),
                      ),
                    if (member.interests.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        member.interests.take(2).join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Styles.quicksand10.copyWith(
                          color: const Color(0xFFD9B4FF),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
