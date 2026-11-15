import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/constants/app_tokens.dart';
import '../../../../core/network/customer_api.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../discovery/data/datasources/local_profile_data_source.dart';
import '../../../profile/presentation/state/demo_controller.dart';
import '../../data/datasources/local_settings_data_source.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});
  static const _items = [
    (
      'discoverable',
      'Profile visibility preview',
      'Toggle the local visibility label below. This does not publish a profile.',
    ),
    (
      'notifications',
      'Notifications',
      'Choose whether you receive in-app inbox messages.',
    ),
    ('online', 'Online availability', 'Show your fictional profile as active.'),
    ('quiet', 'Quiet mode', 'Hide optional sample notification badges.'),
  ];
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(demoControllerProvider);
    final controller = ref.read(demoControllerProvider.notifier);
    Future<void> toggle(String key) async {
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

    return PageScroll(
      children: [
        const PageHeading(
          eyebrow: 'PREFERENCES',
          title: 'Settings',
          subtitle: 'Control your demo profile and privacy.',
        ),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: _items
                .map(
                  (item) => SwitchListTile(
                    value: state.settings[item.$1] ?? false,
                    onChanged: (_) => toggle(item.$1),
                    title: Text(
                      item.$2,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      item.$3,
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
                )
                .toList(),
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
            controller.signOut();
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
    final state = ref.watch(demoControllerProvider);
    final items = [
      (
        'Consent before calling',
        'Your camera preview starts only after you choose a local preview. The call never connects to another person.',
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
        'Fictional profiles',
        'All profiles are sample characters. Report and block actions only affect local demo state.',
        Icons.shield_outlined,
      ),
    ];
    return PageScroll(
      children: [
        const PageHeading(
          eyebrow: 'YOUR SAFETY',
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
        const Text(
          'Blocked profiles',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        if (state.blocked.isEmpty)
          const StateNote(
            icon: Icons.block,
            title: 'No blocked profiles',
            message: 'Profiles you block are hidden from your local discovery.',
          ),
        for (final id in state.blocked)
          Builder(
            builder: (context) {
              final person = personById(id);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: Color(person.color),
                        child: Text(person.initial),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text('${person.name} · blocked locally')),
                      TextButton(
                        onPressed: () {
                          ref.read(demoControllerProvider.notifier).unblock(id);
                          showLocalMessage(
                            context,
                            '${person.name} unblocked.',
                          );
                        },
                        child: const Text('Unblock'),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        if (state.reports.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Text(
            'Local demo reports',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          for (final id in state.reports)
            Padding(
              padding: const EdgeInsets.only(top: 7),
              child: AppCard(
                child: Row(
                  children: [
                    const Icon(Icons.report_outlined, color: AppTokens.gold),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text('${personById(id).name} · sample report'),
                    ),
                    const Text(
                      'Saved locally',
                      style: TextStyle(color: AppTokens.dim, fontSize: 10),
                    ),
                  ],
                ),
              ),
            ),
        ],
        const SizedBox(height: 10),
        const StateNote(
          icon: Icons.report_outlined,
          title: 'Reports are simulated',
          message:
              'A report is saved locally as a demo action. No moderation team is notified.',
        ),
      ],
    );
  }
}

class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key});
  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  int _open = -1;
  @override
  Widget build(BuildContext context) => PageScroll(
    children: [
      const PageHeading(
        eyebrow: 'NEED A HAND?',
        title: 'Help & FAQ',
        subtitle: 'About this local prototype.',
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
                entry.value.$1,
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
                  entry.value.$2,
                  style: const TextStyle(color: AppTokens.muted, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 8),
      const StateNote(
        icon: Icons.info_outline,
        title: 'Static prototype',
        message:
            'Backend services, OTP, calls, payments, push notifications and moderation are not connected.',
      ),
    ],
  );
}
