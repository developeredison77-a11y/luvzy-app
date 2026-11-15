import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/constants/app_tokens.dart';
import '../../../../core/network/customer_api.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../profile/presentation/state/demo_controller.dart';
import '../../data/datasources/local_wallet_data_source.dart';

class WalletScreen extends ConsumerWidget {
  const WalletScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(demoControllerProvider);
    final controller = ref.read(demoControllerProvider.notifier);
    return PageScroll(
      children: [
        const PageHeading(
          eyebrow: 'COIN WALLET',
          title: 'Buy calling coins',
          subtitle:
              'Top up your calling balance. Displayed prices are illustrative only.',
        ),
        AppCard(
          gradient: const LinearGradient(
            colors: [Color(0xFF472475), Color(0xFF201A3E)],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'AVAILABLE CALLING BALANCE',
                style: TextStyle(
                  fontSize: 10,
                  letterSpacing: 1.2,
                  color: Color(0xFFD7B2FF),
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                '🪙 ${state.walletCoins}',
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const Text(
                'Purchased demo coins are for calls only. They cannot be withdrawn.',
                style: TextStyle(color: AppTokens.muted, fontSize: 11),
              ),
              const SizedBox(height: 10),
              OutlineButton(
                label: 'Preview low balance',
                onPressed: () {
                  controller.setLowBalance();
                  showLocalMessage(
                    context,
                    'Wallet set to 25 demo coins to test insufficient balance.',
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'Choose a coin pack',
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth > 600 ? 2 : 1;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: demoCoinPacks.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: cols == 1 ? 2.1 : 1.75,
              ),
              itemBuilder: (context, i) {
                final pack = demoCoinPacks[i];
                return _CoinPackCard(
                  coins: pack.$1,
                  price: pack.$2,
                  label: pack.$3,
                  onTap: () => _confirmPack(context, ref, pack.$1, pack.$2),
                );
              },
            );
          },
        ),
        const SizedBox(height: 15),
        const StateNote(
          icon: Icons.info_outline,
          title: 'Prototype checkout',
          message:
              'Confirming adds fictional coins locally. No card, UPI, money or external checkout is involved.',
        ),
        if (state.coinHistory.isNotEmpty) ...[
          const SizedBox(height: 18),
          const Text(
            'Demo top-up history',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          ...state.coinHistory.reversed
              .take(4)
              .map(
                (entry) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard(
                    child: Row(
                      children: [
                        const Icon(
                          Icons.add_circle_outline,
                          color: AppTokens.good,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            '+${entry['coins']} coins · ₹${entry['rupees']} (simulated)',
                          ),
                        ),
                        Text(
                          _shortDate('${entry['date']}'),
                          style: const TextStyle(
                            color: AppTokens.dim,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
        ],
        const SizedBox(height: 15),
        const StateNote(
          icon: Icons.shield_outlined,
          title: 'No real payment processing',
          message:
              'Balances in this interface are not funds or transaction records. Production payment security requires a trusted backend.',
        ),
      ],
    );
  }

  Future<void> _confirmPack(
    BuildContext context,
    WidgetRef ref,
    int coins,
    double rupees,
  ) async {
    final yes = await showConfirmDialog(
      context,
      title: 'Confirm sample coin pack',
      message:
          'Add $coins fictional coins (displayed price ₹${rupees.toInt()}) to the local calling balance? You will not be charged.',
      confirm: 'Confirm demo top-up',
    );
    if (yes == true) {
      ref.read(demoControllerProvider.notifier).addCoins(coins, rupees);
      if (context.mounted) {
        showLocalMessage(
          context,
          '$coins demo coins added · no payment taken.',
        );
      }
    }
  }
}

class _CoinPackCard extends StatelessWidget {
  const _CoinPackCard({
    required this.coins,
    required this.price,
    required this.label,
    required this.onTap,
  });
  final int coins;
  final double price;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(15),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.monetization_on_outlined, color: AppTokens.gold),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                label.toUpperCase(),
                style: const TextStyle(
                  fontSize: 9,
                  letterSpacing: 1,
                  color: AppTokens.violet,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          '🪙 $coins coins',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 19),
        ),
        Text(
          '$coins calling coins · demo',
          style: const TextStyle(color: AppTokens.muted, fontSize: 11),
        ),
        const Spacer(),
        Row(
          children: [
            Expanded(
              child: Text(
                '₹${price.toInt()}',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            SizedBox(
              height: 40,
              child: GradientButton(
                label: 'Get coins',
                compact: true,
                onPressed: onTap,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class EarningsScreen extends ConsumerWidget {
  const EarningsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(demoControllerProvider);
    final controller = ref.read(demoControllerProvider.notifier);
    final available = state.withdrawalAvailable;
    final eligibility = controller.withdrawalEligibility();
    return PageScroll(
      children: [
        const PageHeading(
          eyebrow: 'YOUR REWARDS',
          title: 'Earnings',
          subtitle: 'Illustrative coins and activity from the fictional demo.',
        ),
        AppCard(
          gradient: const LinearGradient(
            colors: [Color(0xFF372065), Color(0xFF1A2140)],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Eyebrow('SAMPLE REWARD BALANCE'),
              const SizedBox(height: 8),
              Text(
                '₹${available.toStringAsFixed(available % 1 == 0 ? 0 : 2)}',
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                '${state.rewardCoins} earned reward coins · 4 coins = ₹1 (demo)',
                style: const TextStyle(color: AppTokens.muted, fontSize: 11),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: GradientButton(
                  label: 'Request demo withdrawal',
                  icon: Icons.account_balance_outlined,
                  onPressed: eligibility.isEmpty
                      ? () => _withdraw(context, ref)
                      : null,
                ),
              ),
              if (eligibility.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    eligibility,
                    style: const TextStyle(
                      color: AppTokens.muted,
                      fontSize: 11,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 15),
        const Text(
          'Today · sample activity',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final item in sampleEarningsOverview)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 7),
                  child: AppCard(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.$1,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          item.$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppTokens.muted,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 15),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Last 7 days · fictional values',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 116,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: sampleEarningsChart
                      .map(
                        (value) => Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  '${value ~/ 1000}.${(value % 1000) ~/ 100}k',
                                  style: const TextStyle(
                                    color: AppTokens.dim,
                                    fontSize: 8,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  height: value / 40,
                                  decoration: BoxDecoration(
                                    gradient: AppTokens.gradient,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  '${sampleEarningsChart.indexOf(value) + 4} Nov',
                                  style: const TextStyle(
                                    fontSize: 8,
                                    color: AppTokens.dim,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 15),
        const StateNote(
          icon: Icons.info_outline,
          title: 'Separate balances',
          message:
              'Calling coins are purchased and cannot be withdrawn. Reward coins are fictional sample earnings. No money is transferred.',
        ),
        const SizedBox(height: 15),
        const Text(
          'Recent activity',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 7),
        for (final item in sampleEarningsActivity)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 17,
                    backgroundColor: AppTokens.surface3,
                    child: Icon(
                      Icons.videocam_outlined,
                      size: 17,
                      color: AppTokens.violet,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.$1,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          item.$2,
                          style: const TextStyle(
                            color: AppTokens.muted,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    item.$3,
                    style: const TextStyle(
                      color: AppTokens.good,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (state.withdrawals.isNotEmpty) ...[
          const SizedBox(height: 10),
          const Text(
            'Withdrawal requests',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          for (final request in state.withdrawals.reversed)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: AppCard(
                child: Row(
                  children: [
                    const Icon(Icons.hourglass_top, color: AppTokens.gold),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        '₹${request.amount} · ${request.method} · demo only',
                      ),
                    ),
                    Text(
                      request.status,
                      style: const TextStyle(
                        color: AppTokens.muted,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }

  Future<void> _withdraw(BuildContext context, WidgetRef ref) async {
    final state = ref.read(demoControllerProvider);
    final amount = TextEditingController(text: '500');
    String method = '';
    bool acknowledged = false;
    final result = await showModalBottomSheet<(double, String, bool)>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTokens.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            19,
            20,
            MediaQuery.viewInsetsOf(context).bottom + 18,
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppTokens.dim,
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                ),
                const SizedBox(height: 15),
                const Eyebrow('SAMPLE WITHDRAWAL'),
                const SizedBox(height: 7),
                const Text(
                  'Request a demo withdrawal',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 21),
                ),
                Text(
                  'Available sample rewards: ₹${state.withdrawalAvailable.toStringAsFixed(2)}. No payout is sent.',
                  style: const TextStyle(color: AppTokens.muted, fontSize: 12),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText:
                        'Amount in ₹ · minimum ₹500 · max ₹${state.withdrawalAvailable.toStringAsFixed(2)}',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: method.isEmpty ? null : method,
                  decoration: const InputDecoration(
                    labelText: 'Withdrawal method',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'Demo bank transfer',
                      child: Text('Bank transfer (demo only)'),
                    ),
                    DropdownMenuItem(
                      value: 'Demo UPI',
                      child: Text('UPI (demo only)'),
                    ),
                  ],
                  onChanged: (value) =>
                      setSheetState(() => method = value ?? ''),
                ),
                CheckboxListTile(
                  value: acknowledged,
                  contentPadding: EdgeInsets.zero,
                  onChanged: (value) =>
                      setSheetState(() => acknowledged = value ?? false),
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text(
                    'This is a sample request, not a payout. Do not enter real bank credentials.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                const SizedBox(height: 8),
                GradientButton(
                  label: 'Submit withdrawal request',
                  onPressed: () {
                    final parsed = double.tryParse(amount.text) ?? double.nan;
                    Navigator.pop(context, (parsed, method, acknowledged));
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    amount.dispose();
    if (result == null || !context.mounted) return;
    final error = ref
        .read(demoControllerProvider.notifier)
        .requestWithdrawal(
          amount: result.$1,
          method: result.$2,
          acknowledged: result.$3,
        );
    if (error.isNotEmpty) {
      showLocalMessage(context, error);
      return;
    }
    showLocalMessage(
      context,
      'Demo withdrawal request submitted. No money sent.',
    );
  }
}

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inbox = ref.watch(notificationInboxProvider);
    final notifications = inbox.valueOrNull?['data'] as List? ?? const [];
    Future<void> markAllRead() async {
      try {
        await ref.read(customerApiProvider).markAllRead();
        ref.invalidate(notificationInboxProvider);
        if (context.mounted) {
          showLocalMessage(context, 'All notifications marked as read.');
        }
      } on CustomerApiException catch (error) {
        if (context.mounted) showLocalMessage(context, error.message);
      }
    }

    return PageScroll(
      children: [
        Row(
          children: [
            const Expanded(
              child: PageHeading(
                eyebrow: 'IN THE LOOP',
                title: 'Notifications',
                subtitle: 'Updates sent to your LUVZY in-app inbox.',
              ),
            ),
            TextButton(
              onPressed:
                  notifications.any((item) => (item as Map)['read_at'] == null)
                  ? markAllRead
                  : null,
              child: const Text('Mark all read'),
            ),
          ],
        ),
        if (inbox.isLoading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (inbox.hasError) ...[
          StateNote(
            icon: Icons.lock_outline,
            title: 'Inbox unavailable',
            message: inbox.error is CustomerApiException
                ? (inbox.error! as CustomerApiException).message
                : 'Your notification inbox could not be loaded. Sign in again or retry.',
          ),
          OutlineButton(
            label: 'Sign in again',
            icon: Icons.login_rounded,
            onPressed: () => context.go(AppRoutes.login),
          ),
        ] else if (notifications.isEmpty)
          const StateNote(
            icon: Icons.notifications_none_rounded,
            title: 'Your inbox is empty',
            message: 'New in-app notifications will appear here.',
          ),
        ...notifications.map((raw) {
          final item = Map<String, Object?>.from(raw as Map);
          final id = (item['id'] as num).toInt();
          final unread = item['read_at'] == null;
          return Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: AppCard(
              onTap: () async {
                if (unread) {
                  try {
                    await ref.read(customerApiProvider).markRead(id);
                    ref.invalidate(notificationInboxProvider);
                  } on CustomerApiException catch (error) {
                    if (context.mounted) {
                      showLocalMessage(context, error.message);
                    }
                  }
                }
              },
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    backgroundColor: AppTokens.surface3,
                    child: Icon(
                      Icons.notifications_none_rounded,
                      color: AppTokens.violet,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${item['title'] ?? ''}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${item['message'] ?? ''}',
                          style: const TextStyle(
                            color: AppTokens.muted,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _shortDate('${item['created_at'] ?? ''}'),
                          style: const TextStyle(
                            color: AppTokens.dim,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (unread)
                    const CircleAvatar(
                      radius: 4,
                      backgroundColor: AppTokens.violet,
                    ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 10),
      ],
    );
  }
}

String _shortDate(String value) => value.split('T').first;
