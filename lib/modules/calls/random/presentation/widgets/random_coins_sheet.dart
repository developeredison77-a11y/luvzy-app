import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/busy_back_guard.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../wallet/domain/entities/coin_package.dart';
import '../../../../wallet/purchase/presentation/bloc/purchase_bloc.dart';
import '../../../../wallet/purchase/presentation/bloc/purchase_state.dart';
import '../../../../wallet/wallet/presentation/widgets/coin_pack_grid.dart';
import '../bloc/random_match_bloc.dart';
import '../bloc/random_match_state.dart';

/// Opens the coins sheet: Home's coin packs (the wallet's pack tiles) when
/// checkout is offered, otherwise the not-enough text and "View packs". The
/// packs stay while a purchase runs (the pack being bought shows a spinner)
/// and while its credit is pending. The sheet closes itself when the bloc
/// leaves the coins states.
Future<void> showRandomCoinsSheet(
  BuildContext context, {
  required RandomMatchBloc match,
  required PurchaseBloc purchase,
  required ValueChanged<CoinPackage> onBuy,
  required VoidCallback onOpenWallet,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Glass.sheetFill,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(
      top: Radius.circular(Glass.sheetRadius),
    ),
    side: BorderSide(color: Glass.border),
  ),
  builder: (context) => MultiBlocProvider(
    providers: [
      BlocProvider<RandomMatchBloc>.value(value: match),
      BlocProvider<PurchaseBloc>.value(value: purchase),
    ],
    child: RandomCoinsSheet(onBuy: onBuy, onOpenWallet: onOpenWallet),
  ),
);

/// The coins panel text for [state]: what is needed and what the member has.
String randomNotEnoughText(RandomMatchState state) {
  final l10n = appText;
  if (state is! RandomMatchCoinsState) return '';
  final balance = state.balance;
  return balance == null
      ? l10n.randomMatchNotEnoughNeed(state.requiredCoins)
      : l10n.randomMatchNotEnough(state.requiredCoins, balance);
}

class RandomCoinsSheet extends StatelessWidget {
  const RandomCoinsSheet({
    required this.onBuy,
    required this.onOpenWallet,
    super.key,
  });

  final ValueChanged<CoinPackage> onBuy;
  final VoidCallback onOpenWallet;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return BlocConsumer<RandomMatchBloc, RandomMatchState>(
      listenWhen: (_, next) => next is! RandomMatchCoinsState,
      listener: (context, _) {
        // Not pop(): a wallet page opened over the sheet must stay.
        final route = ModalRoute.of(context);
        if (route != null && route.isActive) {
          Navigator.of(context).removeRoute(route);
        }
      },
      buildWhen: (_, next) => next is RandomMatchCoinsState,
      builder: (context, state) {
        if (state is! RandomMatchCoinsState) return const SizedBox.shrink();
        final running = context.select<PurchaseBloc, bool>(
          (bloc) => bloc.state is PurchaseInProgress,
        );
        final buyingId = state is RandomMatchPurchasing && running
            ? state.buyingId
            : null;
        return BusyBackGuard(
          busy: running,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.randomMatchSheetTitle,
                    style: Styles.quicksand20SemiBold.copyWith(
                      color: Palette.white,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    randomNotEnoughText(state),
                    key: const ValueKey('random-not-enough'),
                    style: Styles.quicksand14.copyWith(color: Palette.muted),
                  ),
                  const SizedBox(height: 16),
                  if (state.checkoutOffered)
                    CoinPackGrid(
                      packages: state.packs,
                      playProducts: state.play?.products,
                      // A tap without a price says why and asks again.
                      disableUnsold: false,
                      onBuy: running ? null : onBuy,
                      busyId: buyingId,
                    )
                  else
                    GradientButton(
                      label: l10n.randomMatchViewPacks,
                      onPressed: running ? null : onOpenWallet,
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
