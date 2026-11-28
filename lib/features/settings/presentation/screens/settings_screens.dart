import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/constants/app_tokens.dart';
import '../../../../core/text/english_text.dart';
import '../../../../core/network/customer_api.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../calls/presentation/widgets/peer_avatar.dart';
import '../../../profile/presentation/state/demo_controller.dart';
import '../../../profile/presentation/state/profile_providers.dart';
import '../../../safety/data/safety_models.dart';
import '../../../safety/presentation/state/safety_providers.dart';
import '../../../session/session_controller.dart';
import '../../data/datasources/local_settings_data_source.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  /// Setting key, then the text keys of its title and description.
  static const _items = [
    (
      'discoverable',
      'settings.screen.discoverable.title',
      'settings.screen.discoverable.description',
    ),
    (
      'notifications',
      'common.nav.notifications',
      'settings.screen.notifications.description',
    ),
    (
      'online',
      'settings.screen.online.title',
      'settings.screen.online.description',
    ),
    (
      'quiet',
      'settings.screen.quiet.title',
      'settings.screen.quiet.description',
    ),
  ];
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(demoControllerProvider);
    final controller = ref.read(demoControllerProvider.notifier);
    final online =
        ref.watch(myProfileProvider).valueOrNull?.online ??
        state.settings['online'] == true;
    Future<void> toggle(String key) async {
      if (key == 'online') {
        final error = await ref
            .read(myProfileProvider.notifier)
            .setOnline(!online);
        if (error != null && context.mounted) showLocalMessage(context, error);
        return;
      }
      if (key == 'notifications') {
        final next = !(state.settings[key] ?? false);
        try {
          await ref.read(customerApiProvider).setNotificationsEnabled(next);
          controller.toggleSetting(key);
          ref.invalidate(notificationInboxProvider);
        } on CustomerApiException catch (error) {
          if (context.mounted) showLocalMessage(context, error.message);
        }
        return;
      }
      controller.toggleSetting(key);
    }

    final l10n = EnglishText.instance;
    return PageScroll(
      children: [
        PageHeading(
          eyebrow: 'Preferences',
          title: 'Settings',
          subtitle: 'Control your profile and privacy.',
        ),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              ..._items.map(
                (item) => SwitchListTile(
                  value: item.$1 == 'online'
                      ? online
                      : state.settings[item.$1] ?? false,
                  onChanged: (_) => toggle(item.$1),
                  title: Text(
                    l10n.t(item.$2),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    l10n.t(item.$3),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTokens.muted,
                    ),
                  ),
                  activeColor: AppTokens.violet,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 2,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 13),
        const SizedBox(height: 12),
        StateNote(
          icon: Icons.info_outline,
          title: state.settings['discoverable'] == true
              ? 'Visibility preview: listed'
              : 'Visibility preview: hidden',
          message:
              'Your notification preference is saved to your account. Other profile, discovery, and community settings remain local previews.',
        ),
        const SizedBox(height: 14),
        OutlineButton(
          label: 'Sign out',
          icon: Icons.logout,
          onPressed: () async {
            try {
              await ref.read(customerApiProvider).logout();
            } on CustomerApiException catch (error) {
              if (context.mounted) showLocalMessage(context, error.message);
            }
            ref.read(sessionControllerProvider.notifier).markSignedOut();
            ref.invalidate(notificationInboxProvider);
            if (context.mounted) context.go(AppRoutes.welcome);
          },
        ),
      ],
    );
  }
}

class SafetyScreen extends ConsumerWidget {
  const SafetyScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blocked = ref.watch(blockedMembersProvider);
    final items = [
      (
        'Consent before calling',
        'Your microphone and camera start only after you place or accept a call, and you can end any call at any time.',
        Icons.videocam_outlined,
      ),
      (
        'Take your time',
        'Keep conversations respectful and share only what feels comfortable.',
        Icons.favorite_border,
      ),
      (
        'Control your profile',
        'Change discoverability or online status from Settings.',
        Icons.tune,
      ),
      (
        'Report or block anyone',
        'Open a member\'s profile and choose Report or block at any time. Blocked members are hidden from you and cannot see you.',
        Icons.shield_outlined,
      ),
    ];
    return PageScroll(
      children: [
        PageHeading(
          eyebrow: 'Your safety',
          title: 'Safety center',
          subtitle: 'Private, respectful connections start with control.',
        ),
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: AppCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(item.$3, color: AppTokens.violet),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.$1,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.$2,
                          style: const TextStyle(
                            color: AppTokens.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 6),
        Text(
          'Blocked profiles',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        if (blocked.loading && blocked.items.isEmpty)
          const LoadingSkeleton(height: 72, radius: 22)
        else if (blocked.error != null && blocked.items.isEmpty) ...[
          StateNote(
            icon: Icons.lock_outline,
            title: 'Blocked profiles unavailable',
            message: blocked.error!,
          ),
          const SizedBox(height: 8),
          OutlineButton(
            label: 'Retry',
            icon: Icons.refresh,
            onPressed: ref.read(blockedMembersProvider.notifier).refresh,
          ),
        ] else if (blocked.isEmpty)
          StateNote(
            icon: Icons.block,
            title: 'No blocked profiles',
            message: 'Profiles you block are hidden from your discovery.',
          ),
        for (final member in blocked.items)
          _BlockedRow(
            member: member,
            busy: blocked.unblocking.contains(member.id),
            onUnblock: () async {
              final error = await ref
                  .read(blockedMembersProvider.notifier)
                  .unblock(member);
              if (!context.mounted) return;
              showLocalMessage(
                context,
                error ??
                    EnglishText.instance.t('safety.blocked.unblocked', {
                      'name': member.name,
                    }),
              );
            },
          ),
        if (blocked.error != null && blocked.items.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              blocked.error!,
              style: const TextStyle(color: AppTokens.danger, fontSize: 12),
            ),
          ),
        if (blocked.hasMore)
          OutlineButton(
            label: blocked.loadingMore ? 'Loading…' : 'Load more',
            onPressed: blocked.loadingMore
                ? null
                : ref.read(blockedMembersProvider.notifier).loadMore,
          ),
        const SizedBox(height: 10),
        StateNote(
          icon: Icons.report_outlined,
          title: 'Reports are reviewed',
          message:
              'Reports are sent to the LUVZY team for review. You can report the same member again once an earlier report has been resolved.',
        ),
      ],
    );
  }
}

class _BlockedRow extends StatelessWidget {
  const _BlockedRow({
    required this.member,
    required this.busy,
    required this.onUnblock,
  });
  final BlockedMember member;
  final bool busy;
  final VoidCallback onUnblock;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: AppCard(
      child: Row(
        children: [
          PeerAvatar(name: member.name, photoUrl: member.photo, size: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              EnglishText.instance.t('safety.blocked.row', {
                'title': member.title,
              }),
            ),
          ),
          TextButton(
            onPressed: busy ? null : onUnblock,
            child: Text(busy ? 'Unblocking…' : 'Unblock'),
          ),
        ],
      ),
    ),
  );
}

class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key});
  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  int _open = -1;
  @override
  Widget build(BuildContext context) {
    final l10n = EnglishText.instance;
    return PageScroll(
      children: [
        PageHeading(
          eyebrow: 'Need a hand?',
          title: 'Help & FAQ',
          subtitle: 'Answers to common questions.',
        ),
        ...demoFaq.asMap().entries.map(
          (entry) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              padding: EdgeInsets.zero,
              child: ExpansionTile(
                key: ValueKey(entry.key),
                initiallyExpanded: _open == entry.key,
                onExpansionChanged: (value) =>
                    setState(() => _open = value ? entry.key : -1),
                title: Text(
                  l10n.t(entry.value.$1),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                iconColor: AppTokens.violet,
                collapsedIconColor: AppTokens.dim,
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  Text(
                    l10n.t(entry.value.$2),
                    style: const TextStyle(
                      color: AppTokens.muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        StateNote(
          icon: Icons.info_outline,
          title: 'Safety and your account',
          message:
              'Report or block a member from their profile, manage blocked profiles in the Safety center, and delete your account from My profile.',
        ),
      ],
    );
  }
}
