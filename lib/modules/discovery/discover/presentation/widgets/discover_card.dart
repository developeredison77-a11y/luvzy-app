import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../domain/entities/member_profile.dart';
import '../../../presentation/widgets/member_title.dart';

/// A member's card in the Discover deck.
class DiscoverCard extends StatelessWidget {
  const DiscoverCard({required this.member, required this.onOpen, super.key});

  final MemberProfile member;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final title = memberTitle(l10n, member.name, member.age);
    return Semantics(
      button: true,
      label: l10n.discoveryExploreOpenProfile(title),
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onOpen,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            fit: StackFit.expand,
            children: [
              MemberPhoto(name: member.name, photoUrl: member.photoUrl),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00201A37), Color(0xE6090B18)],
                  ),
                ),
              ),
              if (member.city.isNotEmpty)
                PositionedDirectional(
                  start: 17,
                  end: 17,
                  top: 17,
                  child: Align(
                    alignment: AlignmentDirectional.topStart,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xAA25173B),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Palette.line),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 7,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.location_on_outlined,
                              size: 14,
                              color: Palette.violet,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                member.city,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Styles.quicksand11SemiBold.copyWith(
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
              PositionedDirectional(
                start: 18,
                end: 18,
                bottom: 18,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Styles.quicksand24.copyWith(
                        color: Palette.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (member.work.isNotEmpty)
                      Text(
                        member.work,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Styles.quicksand14.copyWith(
                          color: Palette.muted,
                        ),
                      ),
                    if (member.bio.isNotEmpty) ...[
                      const SizedBox(height: 7),
                      Text(
                        member.bio,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: Styles.quicksand13.copyWith(
                          color: Palette.white,
                        ),
                      ),
                    ],
                    if (member.interests.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final value in member.interests.take(6))
                            Chip(
                              label: Text(value),
                              labelStyle: Styles.quicksand10.copyWith(
                                color: Palette.white,
                              ),
                              visualDensity: VisualDensity.compact,
                              backgroundColor: const Color(0xAA34224E),
                              side: const BorderSide(color: Palette.line),
                            ),
                        ],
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
