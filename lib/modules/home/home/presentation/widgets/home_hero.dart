import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/hero_call_anchor.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import 'home_random_call.dart';

/// The Home hero: the eyebrow, the welcome line, and the Start Random Call
/// (boys) and Explore People buttons.
class HomeHero extends StatelessWidget {
  const HomeHero({required this.readRole, required this.onExplore, super.key});

  final String? Function() readRole;

  /// Null hides the Explore button (girls have no Explore).
  final VoidCallback? onExplore;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: Glass.fill,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Glass.borderStrong),
        boxShadow: Glass.glow(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(header: true, child: Eyebrow(text.homeHeroEyebrow)),
          const SizedBox(height: 8),
          Text(
            text.homeHeroText,
            style: Styles.quicksand14.copyWith(color: colors.textMuted),
          ),
          if (onExplore case final explore?) ...[
            const SizedBox(height: 16),
            HomeRandomCall(
              readRole: readRole,
              builder: (context, view) => view.eligible
                  ? Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: HeroCallAnchor(
                        child: GradientButton(
                          label: text.homeHeroStartRandomCall,
                          icon: Icons.videocam_rounded,
                          busy: view.busy,
                          onPressed: view.start,
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            AppOutlineButton(
              label: text.homeHeroExplore,
              icon: Icons.explore_outlined,
              onPressed: explore,
            ),
          ],
        ],
      ),
    );
  }
}
