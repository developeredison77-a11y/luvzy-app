import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_tokens.dart';
import '../../../../core/text/english_text.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../data/wallet_models.dart';
import '../state/wallet_providers.dart';

/// Shows a message when a purchase finishes. Call from `build` of any screen
/// that can start a purchase.
void listenPurchaseResults(BuildContext context, WidgetRef ref) {
  ref.listen<PurchaseState>(purchaseControllerProvider, (previous, next) {
    if (previous?.phase == next.phase) return;
    switch (next.phase) {
      case PurchasePhase.succeeded ||
          PurchasePhase.pending ||
          PurchasePhase.failed ||
          PurchasePhase.cancelled ||
          PurchasePhase.unavailable:
        final message = next.message;
        if (message != null && context.mounted) {
          showLocalMessage(context, message);
        }
        ref.read(purchaseControllerProvider.notifier).acknowledge();
      default:
        break;
    }
  });
}

/// Confirms a pack and hands off to Razorpay Checkout via the purchase
/// controller. The result arrives through [listenPurchaseResults].
Future<void> confirmAndBuyPack(
  BuildContext context,
  WidgetRef ref,
  CoinPackage package,
) async {
  final payments = ref.read(walletProvider).valueOrNull?.payments;
  final l10n = EnglishText.instance;
  final yes = await showConfirmDialog(
    context,
    title: 'Confirm coin pack',
    message: l10n.t(
      payments?.isTestMode == true
          ? 'wallet.confirm_pack.message_test'
          : 'wallet.confirm_pack.message',
      {'coins': package.totalCoins, 'price': package.priceText},
    ),
    confirm: 'Continue to payment',
  );
  if (yes == true) {
    await ref.read(purchaseControllerProvider.notifier).buy(package);
  }
}

/// Compact pack picker used from inside a live call.
Future<void> showCoinPackSheet(BuildContext context, WidgetRef ref) =>
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTokens.surface,
      builder: (sheetContext) => Consumer(
        builder: (_, sheetRef, __) {
          final packages = sheetRef.watch(coinPackagesProvider);
          final payments = sheetRef.watch(walletProvider).valueOrNull?.payments;
          final enabled = payments?.enabled ?? false;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Add coins',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    enabled
                        ? 'Payments are processed securely by Razorpay.'
                        : EnglishText.instance.t(
                            'wallet.sheet.unavailable_note',
                          ),
                    style: const TextStyle(color: AppTokens.muted),
                  ),
                  const SizedBox(height: 14),
                  if (packages.isLoading)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: CircularProgressIndicator(),
                    )
                  else if (packages.hasError)
                    Text(
                      'Coin packs could not be loaded.',
                      style: const TextStyle(color: AppTokens.muted),
                    )
                  else if (enabled)
                    for (final pack
                        in packages.valueOrNull ?? const <CoinPackage>[])
                      ListTile(
                        leading: const Icon(
                          Icons.monetization_on,
                          color: AppTokens.gold,
                        ),
                        title: Text(
                          EnglishText.instance.t('wallet.sheet.pack', {
                            'coins': pack.totalCoins,
                            'price': pack.priceText,
                          }),
                        ),
                        onTap: () {
                          Navigator.pop(sheetContext);
                          confirmAndBuyPack(context, ref, pack);
                        },
                      ),
                ],
              ),
            ),
          );
        },
      ),
    );
