import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/constants/app_tokens.dart';
import '../../../../core/text/english_text.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../wallet/presentation/state/wallet_providers.dart';
import '../../data/call_models.dart';
import '../state/call_controller.dart';
import 'peer_avatar.dart';

/// Confirms and places an outgoing call, then opens the live call screen.
///
/// [rate] is the host's coins per minute when known; [free] means the host
/// takes calls without charge. Both null/false for random matching, where the
/// server decides the host and enforces the balance.
Future<void> startOutgoingCall(
  BuildContext context,
  WidgetRef ref, {
  required CallType type,
  required CallTarget target,
  String? peerName,
  String? peerPhoto,
  int? peerAge,
  int? rate,
  bool free = false,
}) async {
  final router = GoRouter.of(context);
  final messenger = ScaffoldMessenger.of(context);
  void say(String message) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  CallConfig config;
  try {
    config = await ref.read(callConfigProvider.future);
  } catch (_) {
    config = const CallConfig(enabled: false);
  }
  if (!context.mounted) return;
  if (!config.enabled) {
    say('Calling is not available right now. Please try again later.');
    return;
  }

  await ref.read(walletProvider.notifier).refresh();
  if (!context.mounted) return;
  final balance = ref.read(walletBalanceProvider);

  if (!free && rate != null && balance != null && balance < rate) {
    await _offerCoinPacks(context, router, needed: rate, balance: balance);
    return;
  }

  final start = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTokens.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
    ),
    builder: (context) => _ConfirmCallSheet(
      type: type,
      peerName: peerName,
      peerPhoto: peerPhoto,
      peerAge: peerAge,
      rate: rate,
      free: free,
      balance: balance,
    ),
  );
  if (start != true || !context.mounted) return;

  // Captured now: after the call is placed the launching tile may be gone
  // (tab switch, list rebuild), and its `ref` must not be used then.
  final container = ProviderScope.containerOf(context);
  try {
    await runWithLiveCallScreen(
      container,
      router,
      () => container
          .read(activeCallProvider.notifier)
          .startOutgoing(type: type, target: target),
    );
  } on CallStartException catch (error) {
    if (!context.mounted) {
      say(error.message);
      return;
    }
    switch (error.failure) {
      case CallStartFailure.insufficientCoins:
        await _offerCoinPacks(
          context,
          router,
          needed: error.requiredCoins ?? rate,
          balance: error.balance ?? balance,
        );
      case CallStartFailure.permissionBlocked:
        final open = await showConfirmDialog(
          context,
          title: 'Permission needed',
          message: error.message,
          confirm: 'Open settings',
        );
        if (open == true) await openAppSettings();
      default:
        say(error.message);
    }
  }
}

/// Runs [place] (which moves [activeCallProvider] to `starting`) and opens the
/// live call screen the moment that happens, so a call that is ringing or
/// publishing always has a screen to end it, whatever the caller's widget does
/// meanwhile. If [place] throws before the call exists the screen closes itself
/// and the exception reaches the caller; a join failure after that is shown by
/// the screen through the call's end message.
Future<void> runWithLiveCallScreen(
  ProviderContainer container,
  GoRouter router,
  Future<void> Function() place,
) async {
  var opened = false;
  void open() {
    if (opened) return;
    opened = true;
    router.push(AppRoutes.liveCall);
  }

  final subscription = container.listen<ActiveCallState>(activeCallProvider, (
    _,
    next,
  ) {
    if (next.phase == CallPhase.starting) open();
  });
  try {
    await place();
    if (container.read(activeCallProvider).active) open();
  } finally {
    subscription.close();
  }
}

Future<void> _offerCoinPacks(
  BuildContext context,
  GoRouter router, {
  required int? needed,
  required int? balance,
}) async {
  final l10n = EnglishText.instance;
  final key = switch ((needed, balance)) {
    (_?, _?) => 'calls.flow.not_enough_both',
    (_?, null) => 'calls.flow.not_enough_coins',
    (null, _?) => 'calls.flow.not_enough_balance',
    (null, null) => 'calls.flow.not_enough_unknown',
  };
  final buy = await showConfirmDialog(
    context,
    title: 'Not enough coins',
    message: l10n.t(key, {'coins': needed, 'balance': balance}),
    confirm: 'View coin packs',
  );
  if (buy == true) router.go(AppRoutes.wallet);
}

class _ConfirmCallSheet extends StatelessWidget {
  const _ConfirmCallSheet({
    required this.type,
    required this.peerName,
    required this.peerPhoto,
    required this.peerAge,
    required this.rate,
    required this.free,
    required this.balance,
  });
  final CallType type;
  final String? peerName;
  final String? peerPhoto;
  final int? peerAge;
  final int? rate;
  final bool free;
  final int? balance;

  @override
  Widget build(BuildContext context) {
    final video = type == CallType.video;
    final name = peerName;
    final l10n = EnglishText.instance;
    final withBalance = balance != null;
    final params = {'rate': rate, 'balance': balance, 'name': name};
    final String billing;
    if (free) {
      billing = 'This call is free.';
    } else if (rate != null) {
      billing = l10n.t(
        withBalance
            ? 'calls.confirm.billing_rate_balance'
            : 'calls.confirm.billing_rate',
        params,
      );
    } else if (name != null) {
      billing = l10n.t(
        withBalance
            ? 'calls.confirm.billing_name_balance'
            : 'calls.confirm.billing_name',
        params,
      );
    } else {
      billing = l10n.t(
        withBalance
            ? 'calls.confirm.billing_random_balance'
            : 'calls.confirm.billing_random',
        params,
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 26),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Eyebrow(
              l10n.t(
                video
                    ? 'calls.confirm.eyebrow_video'
                    : 'calls.confirm.eyebrow_audio',
              ),
            ),
            const SizedBox(height: 7),
            Text(
              name == null
                  ? 'Start a random call?'
                  : l10n.t('calls.confirm.title_named', {'name': name}),
              style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 13),
            AppCard(
              child: Row(
                children: [
                  name == null
                      ? const CircleAvatar(
                          radius: 24,
                          backgroundColor: AppTokens.surface3,
                          child: Icon(Icons.shuffle, color: AppTokens.violet),
                        )
                      : PeerAvatar(name: name, photoUrl: peerPhoto, size: 48),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      name == null
                          ? 'You will be connected live with someone who is online now.'
                          : l10n.t(
                              video
                                  ? 'calls.confirm.body_video'
                                  : 'calls.confirm.body_audio',
                              {
                                'person': peerAge == null
                                    ? name
                                    : '$name, $peerAge',
                              },
                            ),
                      style: const TextStyle(
                        color: AppTokens.muted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              billing,
              style: const TextStyle(color: AppTokens.muted, fontSize: 12),
            ),
            const SizedBox(height: 15),
            Row(
              children: [
                Expanded(
                  child: OutlineButton(
                    label: 'Cancel',
                    onPressed: () => Navigator.pop(context, false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GradientButton(
                    label: 'Start call',
                    icon: video ? Icons.videocam : Icons.call,
                    onPressed: () => Navigator.pop(context, true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
