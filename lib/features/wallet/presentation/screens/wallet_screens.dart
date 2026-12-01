import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_tokens.dart';
import '../../../../core/text/english_text.dart';
import '../../../../core/network/customer_api.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../data/razorpay_gateway.dart';
import '../../data/wallet_models.dart';
import '../state/wallet_providers.dart';
import '../widgets/coin_purchase.dart';

class WalletScreen extends ConsumerWidget {
  const WalletScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    listenPurchaseResults(context, ref);
    final wallet = ref.watch(walletProvider);
    final packages = ref.watch(coinPackagesProvider);
    final purchase = ref.watch(purchaseControllerProvider);
    final transactions = ref.watch(transactionsProvider);
    final summary = wallet.valueOrNull;
    final payments = summary?.payments;
    final lockOn = ref.watch(razorpayCheckoutEnabledProvider);
    final paymentsUnavailable =
        !lockOn || wallet.hasError || (payments != null && !payments.enabled);
    return PageScroll(
      children: [
        PageHeading(
          eyebrow: 'COIN WALLET',
          title: 'Buy calling coins',
          subtitle:
              'Top up your calling balance. Payments are handled by Razorpay.',
        ),
        AppCard(
          gradient: const LinearGradient(
            colors: [Color(0xFF472475), Color(0xFF201A3E)],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'AVAILABLE CALLING BALANCE',
                style: const TextStyle(
                  fontSize: 10,
                  letterSpacing: 1.2,
                  color: Color(0xFFD7B2FF),
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                '🪙 ${summary?.balance ?? '—'}',
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                'Purchased coins are for calls only. They cannot be withdrawn.',
                style: const TextStyle(color: AppTokens.muted, fontSize: 11),
              ),
            ],
          ),
        ),
        if (wallet.hasError) ...[
          const SizedBox(height: 12),
          StateNote(
            icon: Icons.lock_outline,
            title: 'Wallet unavailable',
            message: wallet.error is CustomerApiException
                ? (wallet.error! as CustomerApiException).message
                : 'Your wallet could not be loaded. Check your connection and retry.',
          ),
          const SizedBox(height: 8),
          OutlineButton(
            label: 'Retry',
            icon: Icons.refresh,
            onPressed: () => ref.invalidate(walletProvider),
          ),
        ] else if (!lockOn || (payments != null && !payments.enabled)) ...[
          const SizedBox(height: 12),
          StateNote(
            icon: Icons.lock_outline,
            title: 'Purchases unavailable',
            message: EnglishText.instance.t(
              !lockOn || (payments?.isPlatformBlocked ?? false)
                  ? 'wallet.purchases_not_in_app.message'
                  : 'wallet.purchases_unavailable.message',
            ),
          ),
        ],
        const SizedBox(height: 20),
        Text(
          'Choose a coin pack',
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        packages.when(
          loading: () => const LoadingSkeleton(height: 110, radius: 22),
          error: (error, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StateNote(
                icon: Icons.lock_outline,
                title: 'Coin packs unavailable',
                message: error is CustomerApiException
                    ? error.message
                    : 'Coin packs could not be loaded.',
              ),
              const SizedBox(height: 8),
              OutlineButton(
                label: 'Retry',
                icon: Icons.refresh,
                onPressed: () => ref.invalidate(coinPackagesProvider),
              ),
            ],
          ),
          data: (items) => items.isEmpty
              ? StateNote(
                  icon: Icons.monetization_on_outlined,
                  title: 'No coin packs yet',
                  message:
                      'Coin packs will appear here when they are available.',
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.maxWidth > 600 ? 2 : 1;
                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: items.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: cols,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: cols == 1 ? 2.1 : 1.75,
                      ),
                      itemBuilder: (context, i) => _CoinPackCard(
                        package: items[i],
                        onTap: purchase.busy || paymentsUnavailable
                            ? null
                            : () => confirmAndBuyPack(context, ref, items[i]),
                      ),
                    );
                  },
                ),
        ),
        const SizedBox(height: 15),
        if (purchase.busy)
          StateNote(
            icon: Icons.hourglass_top,
            title: 'Confirming your payment',
            message:
                'Please keep this screen open while Razorpay and LUVZY confirm the payment.',
          )
        else
          StateNote(
            icon: Icons.info_outline,
            title: payments?.isTestMode == true
                ? 'Razorpay test mode'
                : 'Secure checkout',
            message: payments?.isTestMode == true
                ? 'Payments use Razorpay test mode. No real money is charged.'
                : 'Payments are processed securely by Razorpay. Your card or UPI details never reach LUVZY.',
          ),
        const SizedBox(height: 18),
        Text(
          'Transaction history',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        if (transactions.loading)
          const LoadingSkeleton(height: 56, radius: 18)
        else if (transactions.error != null && transactions.items.isEmpty) ...[
          StateNote(
            icon: Icons.lock_outline,
            title: 'History unavailable',
            message: transactions.error!,
          ),
          const SizedBox(height: 8),
          OutlineButton(
            label: 'Retry',
            icon: Icons.refresh,
            onPressed: () => ref.read(transactionsProvider.notifier).refresh(),
          ),
        ] else if (transactions.isEmpty)
          StateNote(
            icon: Icons.receipt_long_outlined,
            title: 'No transactions yet',
            message: 'Coin purchases and call charges will appear here.',
          )
        else ...[
          for (final entry in transactions.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                child: Row(
                  children: [
                    Icon(
                      entry.isCredit
                          ? Icons.add_circle_outline
                          : Icons.remove_circle_outline,
                      color: entry.isCredit ? AppTokens.good : AppTokens.danger,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(entry.description),
                          Text(
                            EnglishText.instance.t(
                              'wallet.history.balance_after',
                              {'balance': entry.balanceAfter},
                            ),
                            style: const TextStyle(
                              color: AppTokens.muted,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${entry.isCredit ? '+' : '-'}${entry.coins}',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: entry.isCredit
                                ? AppTokens.good
                                : AppTokens.danger,
                          ),
                        ),
                        if (entry.createdAt != null)
                          Text(
                            _shortDate(
                              entry.createdAt!.toLocal().toIso8601String(),
                            ),
                            style: const TextStyle(
                              color: AppTokens.dim,
                              fontSize: 10,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          if (transactions.error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                transactions.error!,
                style: const TextStyle(color: AppTokens.danger, fontSize: 12),
              ),
            ),
          if (transactions.hasMore)
            OutlineButton(
              label: transactions.loadingMore ? 'Loading…' : 'Load more',
              onPressed: transactions.loadingMore
                  ? null
                  : () => ref.read(transactionsProvider.notifier).loadMore(),
            ),
        ],
        const SizedBox(height: 15),
        StateNote(
          icon: Icons.shield_outlined,
          title: 'Your coins',
          message:
              'Coins are added after Razorpay confirms your payment. Every purchase and call charge is listed in your transaction history.',
        ),
      ],
    );
  }
}

class _CoinPackCard extends StatelessWidget {
  const _CoinPackCard({required this.package, required this.onTap});
  final CoinPackage package;
  final VoidCallback? onTap;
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
                (package.label ?? package.name).toUpperCase(),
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
          '🪙 ${EnglishText.instance.t('wallet.pack.total_coins', {'coins': package.totalCoins})}',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 19),
        ),
        Text(
          package.bonusCoins > 0
              ? EnglishText.instance.t('wallet.pack.coins_with_bonus', {
                  'coins': package.coins,
                  'bonus': package.bonusCoins,
                })
              : EnglishText.instance.t('wallet.pack.calling_coins', {
                  'coins': package.coins,
                }),
          style: const TextStyle(color: AppTokens.muted, fontSize: 11),
        ),
        const Spacer(),
        Row(
          children: [
            Expanded(
              child: Text(
                package.priceText,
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

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});
  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  int _page = 1;
  String _category = 'all';

  void _refreshInbox() {
    ref.invalidate(notificationInboxProvider);
    ref.invalidate(notificationPageProvider);
    ref.invalidate(notificationCategoryPageProvider);
  }

  @override
  Widget build(BuildContext context) {
    final inbox = _category == 'all'
        ? ref.watch(notificationInboxProvider)
        : ref.watch(notificationCategoryPageProvider((_category, 1)));
    final pages = [
      inbox,
      for (var page = 2; page <= _page; page++)
        _category == 'all'
            ? ref.watch(notificationPageProvider(page))
            : ref.watch(notificationCategoryPageProvider((_category, page))),
    ];
    final seenIds = <Object?>{};
    final notifications = [
      for (final page in pages)
        for (final item in (page.valueOrNull?['data'] as List? ?? const []))
          if (item is Map && seenIds.add(item['id'])) item,
    ];
    final last = pages.last;
    final meta = last.valueOrNull?['meta'];
    final lastPage = meta is Map
        ? (meta['last_page'] as num?)?.toInt() ?? 1
        : 1;
    final firstMeta = inbox.valueOrNull?['meta'];
    final unreadCount = firstMeta is Map
        ? (firstMeta['unread_count'] as num?)?.toInt()
        : null;
    Future<void> markAllRead() async {
      try {
        await ref.read(customerApiProvider).markAllRead();
        if (!mounted) return;
        _refreshInbox();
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
            Expanded(
              child: PageHeading(
                eyebrow: 'IN THE LOOP',
                title: 'Notifications',
                subtitle: EnglishText.instance.t(
                  'notifications.screen.subtitle',
                ),
              ),
            ),
            TextButton(
              onPressed:
                  (unreadCount ??
                          notifications
                              .where((item) => item['read_at'] == null)
                              .length) >
                      0
                  ? markAllRead
                  : null,
              child: Text('Mark all read'),
            ),
          ],
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final tab in const [
                ('all', 'All'),
                ('matches', 'Matches'),
                ('chats', 'Chats'),
                ('calls', 'Calls'),
                ('system', 'System'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(tab.$2),
                    selected: _category == tab.$1,
                    onSelected: (_) => setState(() {
                      _category = tab.$1;
                      _page = 1;
                    }),
                  ),
                ),
            ],
          ),
        ),
        if (inbox.isLoading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (inbox.hasError) ...[
          StateNote(
            icon: Icons.lock_outline,
            title: EnglishText.instance.t(
              'notifications.inbox.unavailable_title',
            ),
            message: inbox.error is CustomerApiException
                ? (inbox.error! as CustomerApiException).message
                : 'Your notification inbox could not be loaded. Sign in again or retry.',
          ),
          OutlineButton(
            label: 'Retry',
            icon: Icons.refresh_rounded,
            onPressed: () => _category == 'all'
                ? ref.invalidate(notificationInboxProvider)
                : ref.invalidate(
                    notificationCategoryPageProvider((_category, 1)),
                  ),
          ),
        ] else if (notifications.isEmpty)
          StateNote(
            icon: Icons.notifications_none_rounded,
            title: 'Your inbox is empty',
            message: EnglishText.instance.t(
              'notifications.inbox.empty_message',
            ),
          ),
        ...notifications.map((raw) {
          final item = Map<String, Object?>.from(raw);
          final id = (item['id'] as num).toInt();
          final unread = item['read_at'] == null;
          return Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: AppCard(
              onTap: () async {
                if (unread) {
                  try {
                    await ref.read(customerApiProvider).markRead(id);
                    if (!mounted) return;
                    _refreshInbox();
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
        for (var page = 2; page <= _page; page++)
          if (pages[page - 1].hasError)
            OutlineButton(
              label: page == _page ? 'Retry loading more' : 'Retry page $page',
              icon: Icons.refresh_rounded,
              onPressed: () => _category == 'all'
                  ? ref.invalidate(notificationPageProvider(page))
                  : ref.invalidate(
                      notificationCategoryPageProvider((_category, page)),
                    ),
            ),
        if (pages.skip(1).any((page) => page.isLoading))
          const Center(child: CircularProgressIndicator())
        else if (!pages.any((page) => page.hasError) && _page < lastPage)
          OutlineButton(
            label: 'Load more',
            icon: Icons.expand_more,
            onPressed: () {
              _refreshInbox();
              setState(() => _page++);
            },
          ),
        const SizedBox(height: 10),
      ],
    );
  }
}

String _shortDate(String value) => value.split('T').first;
