import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../calls/random/presentation/random_call_action.dart';

/// Boys: the random video call banner. The whole card is one tap target
/// that starts the random call through the shared [RandomCallAction]; the
/// button inside it does the same, so a tap never starts it twice.
class HomeRandomBanner extends StatelessWidget {
  const HomeRandomBanner({required this.readRole, super.key});

  final String? Function() readRole;

  @override
  Widget build(BuildContext context) => RandomCallAction(
    readRole: readRole,
    builder: (context, view) {
      if (!view.eligible) return const SizedBox.shrink();
      final text = appText;
      final colors = AppColors.of(context);
      const radius = BorderRadius.all(Radius.circular(22));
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
                padding: const EdgeInsets.all(18),
                decoration: Glass.decoration(
                  radius: 22,
                  borderColor: Glass.borderStrong,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: const BoxDecoration(
                            gradient: Palette.gradient,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.videocam_rounded,
                            color: Palette.white,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                text.homeRandomEyebrow,
                                style: Styles.quicksandDynamic(
                                  size: 11,
                                  weight: FontWeight.w700,
                                  color: Palette.eyebrow,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                text.homeRandomTitle,
                                style: Styles.quicksand20Bold.copyWith(
                                  color: colors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      text.homeRandomText,
                      style: Styles.quicksand13.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      text.homeRandomNote,
                      style: Styles.quicksand12Medium.copyWith(
                        color: colors.textDim,
                      ),
                    ),
                    const SizedBox(height: 14),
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
