import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../domain/entities/home_promo.dart';
import '../bloc/home_state.dart';
import 'home_placeholders.dart';
import 'home_plan_rates_card.dart';
import 'home_skeleton_style.dart';

/// The girl's plan rates slot of Home, under the hero: bones of the card while
/// it loads, the card once loaded, a retry when the first read failed, and
/// nothing for an account without a plan. A failed reload keeps the card (the
/// bloc keeps what was loaded).
class HomePlanRatesSection extends StatelessWidget {
  const HomePlanRatesSection({
    required this.section,
    required this.onRetry,
    required this.onOpenPlans,
    super.key,
  });

  final HomeSection<HomePromo> section;
  final VoidCallback onRetry;
  final VoidCallback onOpenPlans;

  @override
  Widget build(BuildContext context) {
    final child = switch (section) {
      HomeSectionLoading<HomePromo>() => HomeSkeletonStyle.part(
        context,
        HomePlanRatesCard(
          promo: HomePlaceholders.planRates(),
          onOpenPlans: () {},
        ),
        label: appText.homePromoRatesLoading,
      ),
      HomeSectionFailed<HomePromo>() => _failed(context),
      HomeSectionReady<HomePromo>(:final value) =>
        value is HomePlanRatesPromo
            ? HomePlanRatesCard(promo: value, onOpenPlans: onOpenPlans)
            : null,
    };
    if (child == null) return const SizedBox.shrink();
    return Padding(padding: const EdgeInsets.only(top: 12), child: child);
  }

  Widget _failed(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const ValueKey('home-promo-rates-failed'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: Glass.fill,
          borderRadius: BorderRadius.circular(Glass.cardRadius),
          border: Border.all(color: Glass.border),
          boxShadow: Glass.glow(),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              appText.homePromoRatesFailed,
              style: Styles.quicksand14.copyWith(color: colors.textPrimary),
            ),
            const SizedBox(height: 10),
            AppOutlineButton(
              label: appText.homeTryAgain,
              icon: Icons.refresh_rounded,
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}
