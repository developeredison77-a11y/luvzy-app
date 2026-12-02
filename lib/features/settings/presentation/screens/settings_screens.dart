import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/constants/app_tokens.dart';
import '../../../../core/text/english_text.dart';
import '../../../../core/network/customer_api.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../calls/presentation/widgets/peer_avatar.dart';
import '../../../legal/data/legal_models.dart';
import '../../../legal/presentation/screens/legal_screens.dart';
import '../../../legal/presentation/state/legal_providers.dart';
import '../../../profile/presentation/state/demo_controller.dart';
import '../../../profile/presentation/state/profile_providers.dart';
import '../../../safety/data/safety_models.dart';
import '../../../safety/presentation/state/safety_providers.dart';
import '../../../session/session_controller.dart';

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
        const _SettingsLinks(),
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

/// Help, support and the documents that apply to the member.
class _SettingsLinks extends StatelessWidget {
  const _SettingsLinks();

  @override
  Widget build(BuildContext context) {
    final links = [
      (
        Icons.help_outline,
        'Help center',
        'FAQs, guides and support.',
        () => context.go(AppRoutes.help),
      ),
      (
        Icons.headset_mic_outlined,
        'Contact us',
        'Send a message to the LUVZY team.',
        () => context.go(AppRoutes.contactUs),
      ),
      (
        Icons.menu_book_outlined,
        'Community guidelines',
        'How we keep LUVZY respectful.',
        () => openLegalDocument(context, LegalDocument.guidelines),
      ),
      (
        Icons.description_outlined,
        'Terms of service',
        'The agreement for using LUVZY.',
        () => openLegalDocument(context, LegalDocument.terms),
      ),
      (
        Icons.privacy_tip_outlined,
        'Privacy policy',
        'Read how LUVZY handles personal information.',
        () => openLegalDocument(context, LegalDocument.privacy),
      ),
    ];
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final link in links)
            ListTile(
              leading: Icon(link.$1, color: AppTokens.violet),
              title: Text(
                link.$2,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                link.$3,
                style: const TextStyle(fontSize: 11, color: AppTokens.muted),
              ),
              trailing: const Icon(Icons.chevron_right, color: AppTokens.dim),
              onTap: link.$4,
            ),
        ],
      ),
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
            busy: blocked.unblocking.contains(member.key),
            onUnblock: () async {
              final error = await ref
                  .read(blockedMembersProvider.notifier)
                  .unblock(member);
              if (!context.mounted) return;
              showLocalMessage(
                context,
                error ??
                    (member.isChatOnly
                        ? 'You unblocked messages from ${member.name}. You can message each other again.'
                        : EnglishText.instance.t('safety.blocked.unblocked', {
                            'name': member.name,
                          })),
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  EnglishText.instance.t('safety.blocked.row', {
                    'title': member.title,
                  }),
                ),
                Text(
                  member.isChatOnly ? 'Messages only' : 'Blocked on LUVZY',
                  style: const TextStyle(color: AppTokens.muted, fontSize: 11),
                ),
              ],
            ),
          ),
          Semantics(
            label: member.isChatOnly
                ? 'Unblock messages from ${member.name}'
                : 'Unblock ${member.name}',
            excludeSemantics: true,
            button: true,
            child: TextButton(
              onPressed: busy ? null : onUnblock,
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              child: Text(busy ? 'Unblocking…' : 'Unblock'),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Help & FAQ, loaded from `GET /documents/faq`: search, topics and
/// expandable answers, with links to the Terms, the Privacy Policy and
/// Contact us.
class HelpScreen extends ConsumerStatefulWidget {
  const HelpScreen({super.key});
  @override
  ConsumerState<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends ConsumerState<HelpScreen> {
  final _search = TextEditingController();
  String _category = 'all';
  final Set<String> _open = {};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(faqProvider);
    try {
      await ref.read(faqProvider.future);
    } catch (_) {
      // The questions already shown stay on screen.
    }
  }

  void _showAll() {
    _search.clear();
    setState(() => _category = 'all');
  }

  @override
  Widget build(BuildContext context) {
    final faq = ref.watch(faqProvider);
    final content = faq.valueOrNull;
    final query = _search.text;
    final faqs = (content?.faqs ?? const <FaqItem>[])
        .where(
          (item) =>
              (_category == 'all' || item.category == _category) &&
              item.matches(query),
        )
        .toList();
    return PageScroll(
      onRefresh: _refresh,
      children: [
        PageHeading(
          eyebrow: 'Need a hand?',
          title: 'Help & FAQ',
          subtitle: 'Answers, without the guesswork.',
        ),
        if (content == null && faq.hasError)
          DocumentErrorNote(
            message: legalErrorMessage(faq.error),
            onRetry: () => ref.invalidate(faqProvider),
          )
        else if (content == null)
          const DocumentSkeleton()
        else ...[
          if (faq.hasError && !faq.isLoading) ...[
            DocumentErrorNote(
              message:
                  "We couldn't check for the latest version, so this is the copy last loaded.",
              onRetry: _refresh,
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Search topics, questions, or keywords…',
              suffixIcon: query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(_search.clear),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final category in [
                  const FaqCategory(id: 'all', label: 'All questions'),
                  ...content.categories,
                ])
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(
                      label: Text(category.label),
                      tooltip: category.description.isEmpty
                          ? null
                          : category.description,
                      selected: _category == category.id,
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      onSelected: (_) =>
                          setState(() => _category = category.id),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (faqs.isEmpty) ...[
            StateNote(
              icon: Icons.search_off,
              title: "We couldn't find a match",
              message: 'Try a shorter search or browse all of our help topics.',
            ),
            const SizedBox(height: 8),
            OutlineButton(
              label: 'View all questions',
              icon: Icons.list,
              onPressed: _showAll,
            ),
          ],
          for (final item in faqs)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                padding: EdgeInsets.zero,
                child: ExpansionTile(
                  key: PageStorageKey('faq-${item.id}'),
                  initiallyExpanded: _open.contains(item.id),
                  onExpansionChanged: (value) => setState(
                    () => value ? _open.add(item.id) : _open.remove(item.id),
                  ),
                  title: Text(
                    item.question,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  iconColor: AppTokens.violet,
                  collapsedIconColor: AppTokens.dim,
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  children: [
                    Text(
                      item.answer,
                      style: const TextStyle(
                        color: AppTokens.muted,
                        fontSize: 12,
                      ),
                    ),
                    if (item.links.isNotEmpty)
                      Wrap(
                        spacing: 4,
                        children: [
                          for (final link in item.links)
                            TextButton(
                              onPressed: () => openLegalDocument(context, link),
                              style: TextButton.styleFrom(
                                minimumSize: const Size(48, 48),
                              ),
                              child: Text(link.title),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
        ],
        const SizedBox(height: 8),
        StateNote(
          icon: Icons.headset_mic_outlined,
          title: 'Still need a hand?',
          message:
              "Didn't find your answer? Send our team a message and we'll reply in your account.",
        ),
        const SizedBox(height: 8),
        OutlineButton(
          label: 'Contact us',
          icon: Icons.mail_outline,
          onPressed: () => context.go(AppRoutes.contactUs),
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
