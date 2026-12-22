import 'package:flutter/material.dart';

import '../../../../../../core/text/text.dart';
import '../../../../../../shared/widgets/hero_call_anchor.dart';
import '../home_random_call.dart';
import 'boy_home_parts.dart';
import 'boy_home_tokens.dart';

/// The welcome of the boy's Home: eyebrow, intro and the Start
/// Random Call and Explore People buttons. The buttons sit side by side when
/// both labels fit at the current width and text size, and stack otherwise;
/// Explore People is full width when the member cannot start random calls.
class BoyHomeWelcome extends StatelessWidget {
  const BoyHomeWelcome({
    required this.readRole,
    required this.onExplore,
    super.key,
  });

  final String? Function() readRole;
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(header: true, child: BoyEyebrow(text.homeHeroEyebrow)),
        const SizedBox(height: 8),
        BoyBody(text.homeHeroText, size: 15),
        const SizedBox(height: BoyHomeTokens.gapM),
        HomeRandomCall(
          readRole: readRole,
          builder: (context, view) => view.eligible
              ? HeroCallAnchor(
                  child: BoyButtonPair(
                    primaryLabel: text.homeHeroStartRandomCall,
                    primaryIcon: Icons.videocam_rounded,
                    primaryBusy: view.busy,
                    onPrimary: view.start,
                    secondaryLabel: text.homeHeroExplore,
                    secondaryIcon: Icons.explore_outlined,
                    onSecondary: onExplore,
                  ),
                )
              : SizedBox(
                  width: double.infinity,
                  child: BoyOutlineButton(
                    label: text.homeHeroExplore,
                    icon: Icons.explore_outlined,
                    onPressed: onExplore,
                  ),
                ),
        ),
      ],
    );
  }
}
