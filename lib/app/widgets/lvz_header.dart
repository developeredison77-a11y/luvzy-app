import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_tokens.dart';
import '../../core/network/customer_api.dart';
import '../../features/profile/domain/entities/demo_state.dart';
import '../../features/profile/presentation/state/demo_controller.dart';
import '../../features/profile/presentation/state/profile_providers.dart';
import '../../features/wallet/presentation/state/wallet_providers.dart';
import '../router/app_routes.dart';

class LuvzyHeader extends ConsumerWidget {
  const LuvzyHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(demoControllerProvider);
    final inbox = ref.watch(notificationInboxProvider);
    // Only members who can buy coins show (and therefore load) a balance.
    final balance = state.role == DemoRole.boy
        ? ref.watch(walletBalanceProvider)
        : null;
    // Presence only matters (and only loads the profile) for girl accounts.
    final online = state.role != DemoRole.girl
        ? true
        : ref.watch(myProfileProvider).valueOrNull?.online ??
              state.settings['online'] == true;
    final meta = inbox.valueOrNull?['meta'];
    final unreadCount = meta is Map
        ? (meta['unread_count'] as num?)?.toInt() ?? 0
        : 0;
    final notificationsVisible = state.notificationBadgesVisible;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 5, 14, 8),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => context.go(AppRoutes.home),
            child: Image.asset(
              'assets/images/luvzy_logo.png',
              width: 116,
              height: 32,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Text(
                'LUVZY',
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w900,
                  color: AppTokens.text,
                ),
              ),
            ),
          ),
          const Spacer(),
          if (state.role == DemoRole.girl)
            IconButton(
              onPressed: () async {
                final error = await ref
                    .read(myProfileProvider.notifier)
                    .setOnline(!online);
                if (error != null && context.mounted) {
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(SnackBar(content: Text(error)));
                }
              },
              tooltip: online ? 'Online' : 'Offline',
              icon: Icon(
                Icons.circle,
                size: 12,
                color: online ? AppTokens.good : AppTokens.dim,
              ),
            ),
          if (state.role == DemoRole.boy)
            InkWell(
              onTap: () => context.go(AppRoutes.wallet),
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                child: Text(
                  '🪙 ${balance ?? '—'}',
                  style: const TextStyle(
                    color: AppTokens.gold,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          IconButton(
            onPressed: () => context.go(AppRoutes.notifications),
            tooltip: notificationsVisible
                ? 'Notifications'
                : 'Notification badge hidden in this demo',
            icon: Badge(
              isLabelVisible: notificationsVisible && unreadCount > 0,
              label: Text('$unreadCount'),
              child: const Icon(Icons.notifications_none_rounded),
            ),
          ),
          InkWell(
            onTap: () => context.go(AppRoutes.profile),
            borderRadius: BorderRadius.circular(30),
            child: CircleAvatar(
              radius: 18,
              backgroundColor: AppTokens.surface3,
              child: Text(
                state.name.isEmpty ? 'L' : state.name[0].toUpperCase(),
                style: const TextStyle(
                  color: AppTokens.text,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
