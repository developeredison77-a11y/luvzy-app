import 'package:flutter/material.dart';

import '../../../../../../core/text/text.dart';
import '../../../../../../shared/style/glass.dart';
import '../../../../../../shared/style/palette.dart';
import '../../../../../../shared/widgets/gradient_button.dart';
import '../../../../../../shared/widgets/page_skeleton.dart';
import '../home_random_call.dart';
import 'boy_home_parts.dart';
import 'boy_home_tokens.dart';

/// The boy's random video call card. The whole card is one tap target that
/// starts the random call through the shared [RandomCallAction]; the button
/// inside it does the same, so a tap never starts it twice.
class BoyHomeRandomCard extends StatelessWidget {
  const BoyHomeRandomCard({required this.readRole, super.key});

  final String? Function() readRole;

  /// Below this card width the eyebrow gets its own line.
  static const narrowBelow = 300.0;

  @override
  Widget build(BuildContext context) => HomeRandomCall(
    readRole: readRole,
    builder: (context, view) {
      if (!view.eligible) return const SizedBox.shrink();
      final text = appText;
      final radius = BorderRadius.circular(BoyHomeTokens.radius);
      return Semantics(
        button: true,
        enabled: view.start != null,
        label: '${text.homeRandomTitle}. ${text.homeRandomFind}',
        excludeSemantics: true,
        onTap: view.start,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: Glass.glow(),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              key: const ValueKey('home-random-banner'),
              onTap: view.start,
              borderRadius: radius,
              child: Ink(
                padding: const EdgeInsets.all(BoyHomeTokens.gapM),
                decoration: BoyHomeTokens.cardDecoration(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        // On a narrow card the eyebrow gets its own full-width
                        // line; the icon tile and the title share the row.
                        final narrow = constraints.maxWidth < narrowBelow;
                        final tile = SkeletonBone(
                          radius: BoyHomeTokens.radiusSmall,
                          child: Container(
                            width: BoyHomeTokens.tap,
                            height: BoyHomeTokens.tap,
                            decoration: BoxDecoration(
                              gradient: Palette.gradient,
                              borderRadius: BorderRadius.circular(
                                BoyHomeTokens.radiusSmall,
                              ),
                            ),
                            child: const Icon(
                              Icons.videocam_rounded,
                              color: Palette.white,
                              size: 26,
                            ),
                          ),
                        );
                        final title = BoyTitle(text.homeRandomTitle, size: 22);
                        if (narrow) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              BoyEyebrow(text.homeRandomEyebrow),
                              const SizedBox(height: BoyHomeTokens.gap),
                              Row(
                                children: [
                                  tile,
                                  const SizedBox(width: 12),
                                  Expanded(child: title),
                                ],
                              ),
                            ],
                          );
                        }
                        return Row(
                          children: [
                            tile,
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  BoyEyebrow(text.homeRandomEyebrow),
                                  const SizedBox(height: 4),
                                  title,
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    BoyBody(text.homeRandomText),
                    const SizedBox(height: 6),
                    BoyBody(text.homeRandomNote, size: 13),
                    const SizedBox(height: BoyHomeTokens.gapM),
                    GradientButton(
                      label: text.homeRandomFind,
                      icon: Icons.videocam_rounded,
                      busy: view.busy,
                      onPressed: view.start,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
