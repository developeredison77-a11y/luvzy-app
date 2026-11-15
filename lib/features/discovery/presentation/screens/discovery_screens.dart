import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/constants/app_tokens.dart';
import '../../../../core/navigation/app_navigation.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../profile/presentation/state/demo_controller.dart';
import '../../../profile/domain/entities/demo_state.dart';
import '../../data/datasources/local_profile_data_source.dart';
import '../../domain/entities/person.dart';

class DiscoverScreen extends ConsumerStatefulWidget {
  const DiscoverScreen({super.key});
  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends ConsumerState<DiscoverScreen> {
  final _page = PageController();
  int _current = 0;
  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(demoControllerProvider);
    final controller = ref.read(demoControllerProvider.notifier);
    final people = controller.availablePeople
        .where((person) => !state.passes.contains(person.id))
        .toList();
    if (_current >= people.length) _current = 0;
    if (people.isEmpty) {
      return PageScroll(
        children: [
          const PageHeading(
            eyebrow: 'MEET YOUR VIBE',
            title: 'Discover people',
            subtitle: 'You have viewed every available demo profile.',
          ),
          const StateNote(
            icon: Icons.check_circle_outline,
            title: 'You are all caught up',
            message:
                'Explore profiles or reset your demo account to start again.',
          ),
          const SizedBox(height: 14),
          OutlineButton(
            label: 'Explore profiles',
            onPressed: () => context.go(AppRoutes.explore),
          ),
        ],
      );
    }
    final girl = state.role == DemoRole.girl;
    final person = people[_current];
    return PageScroll(
      children: [
        const PageHeading(
          eyebrow: 'DISCOVER',
          title: 'Find your spark',
          subtitle: 'Swipe through fictional demo profiles.',
        ),
        SizedBox(
          height: MediaQuery.sizeOf(context).height * .53,
          child: PageView.builder(
            controller: _page,
            itemCount: people.length,
            onPageChanged: (value) => setState(() => _current = value),
            itemBuilder: (context, index) => _DiscoverCard(
              person: people[index],
              onOpen: () =>
                  context.push(AppNavigation.profile(people[index].id)),
            ),
          ),
        ),
        const SizedBox(height: 13),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (girl)
              _CircleAction(
                icon: state.sentInterests.contains(person.id)
                    ? Icons.close
                    : Icons.favorite_border,
                label: state.sentInterests.contains(person.id)
                    ? 'Undo'
                    : 'Interest',
                color: AppTokens.pink,
                onTap: () {
                  if (![3, 5, 7].contains(person.id)) {
                    showLocalMessage(
                      context,
                      'Interest can only be sent to a boy profile.',
                    );
                    return;
                  }
                  controller.toggleInterest(person.id);
                  showLocalMessage(
                    context,
                    state.sentInterests.contains(person.id)
                        ? 'Interest withdrawn · demo only.'
                        : 'Interest sent · demo only.',
                  );
                },
              )
            else ...[
              _CircleAction(
                icon: Icons.close,
                label: 'Pass',
                color: AppTokens.muted,
                onTap: () {
                  controller.pass(person.id);
                  setState(() => _current = 0);
                  showLocalMessage(context, 'Skipped ${person.name}.');
                },
              ),
              const SizedBox(width: 26),
              _CircleAction(
                icon: Icons.favorite,
                label: 'Like',
                color: AppTokens.pink,
                onTap: () async {
                  final matched = controller.like(person.id);
                  if (!matched) {
                    showLocalMessage(context, '${person.name} saved to Likes.');
                    return;
                  }
                  final openChat = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      backgroundColor: AppTokens.surface2,
                      title: const Text('It’s a spark!'),
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ProfileAvatar(person: person, size: 74),
                          const SizedBox(height: 10),
                          Text(
                            'You and ${person.name} matched in this demo.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 7),
                          const Text(
                            'No real profile owner is connected.',
                            style: TextStyle(
                              color: AppTokens.muted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Keep exploring'),
                        ),
                        FilledButton.icon(
                          onPressed: () => Navigator.pop(context, true),
                          icon: const Icon(Icons.chat_outlined),
                          label: const Text('Say hello'),
                        ),
                      ],
                    ),
                  );
                  if (openChat == true && context.mounted) {
                    context.go(AppNavigation.conversation(person.id));
                  }
                },
              ),
              const SizedBox(width: 26),
              _CircleAction(
                icon: Icons.videocam_outlined,
                label: 'Call',
                color: AppTokens.violet,
                onTap: () => _callPrompt(
                  context,
                  person,
                  state.walletCoins,
                  controller.callRate(person.id),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 18),
        OutlineButton(
          label: 'Explore all profiles',
          icon: Icons.tune,
          onPressed: () => context.go(AppRoutes.explore),
        ),
        const SizedBox(height: 12),
        const StateNote(
          icon: Icons.shield_outlined,
          title: 'Every profile is fictional',
          message:
              'Likes, interests and matches stay on this device. No profile owner receives your action.',
        ),
      ],
    );
  }
}

Future<void> _callPrompt(
  BuildContext context,
  Person person,
  int balance,
  int rate,
) async {
  final navigator = GoRouter.of(context);
  final start = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTokens.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (context) => Padding(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 28),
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
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 19),
            const Eyebrow('FICTIONAL VIDEO CALL'),
            const SizedBox(height: 7),
            const Text(
              'Confirm your video call',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 13),
            Row(
              children: [
                ProfileAvatar(person: person, size: 58),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${person.name}, ${person.age}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const Text(
                      'Fictional profile · no remote user',
                      style: TextStyle(color: AppTokens.muted, fontSize: 12),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '🪙 $rate coins / minute',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Balance: $balance coins · ${balance ~/ rate} full minutes available',
                    style: const TextStyle(
                      color: AppTokens.muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Your camera preview starts only after tapping Start. No audio/video is sent to another person.',
              style: TextStyle(color: AppTokens.muted, fontSize: 12),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlineButton(
                    label: 'Not now',
                    onPressed: () => Navigator.pop(context, false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GradientButton(
                    label: 'Start preview',
                    icon: Icons.videocam,
                    onPressed: balance >= rate
                        ? () => Navigator.pop(context, true)
                        : null,
                  ),
                ),
              ],
            ),
            if (balance < rate)
              TextButton(
                onPressed: () {
                  Navigator.pop(context, false);
                  navigator.go(AppRoutes.wallet);
                },
                child: const Text('Buy demo coins'),
              ),
          ],
        ),
      ),
    ),
  );
  if (start == true && context.mounted) {
    navigator.push(AppNavigation.callPreview(person.id));
  }
}

class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});
  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  String _search = '';
  String _city = 'All';
  String _interest = 'All';
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(demoControllerProvider);
    final people = ref
        .read(demoControllerProvider.notifier)
        .availablePeople
        .where(
          (person) =>
              (_city == 'All' || person.city == _city) &&
              (_interest == 'All' || person.interests.contains(_interest)) &&
              ('${person.name} ${person.city} ${person.work} ${person.bio} ${person.interests.join(' ')}'
                  .toLowerCase()
                  .contains(_search.toLowerCase())),
        )
        .toList();
    final cities = [
      'All',
      ...{for (final person in demoPeople) person.city},
    ];
    const interests = [
      'All',
      'Travel',
      'Coffee',
      'Music',
      'Art',
      'Food',
      'Books',
      'Fitness',
    ];
    return PageScroll(
      children: [
        const PageHeading(
          eyebrow: 'MEET YOUR VIBE',
          title: 'Explore people',
          subtitle: 'Search profiles and discover shared interests.',
        ),
        TextField(
          onChanged: (value) => setState(() => _search = value),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Search by name, city or interest',
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                value: _city,
                decoration: const InputDecoration(labelText: 'City'),
                items: cities
                    .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                    .toList(),
                onChanged: (v) => setState(() => _city = v ?? 'All'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DropdownButtonFormField<String>(
                value: _interest,
                decoration: const InputDecoration(labelText: 'Interest'),
                items: interests
                    .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                    .toList(),
                onChanged: (v) => setState(() => _interest = v ?? 'All'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 15),
        if (people.isEmpty)
          const StateNote(
            icon: Icons.search_off,
            title: 'No profiles found',
            message: 'Try another search or clear a filter.',
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth > 580 ? 3 : 2;
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: people.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: .72,
                ),
                itemBuilder: (context, i) => _ExploreTile(
                  person: people[i],
                  onTap: () => context.push('/profile/${people[i].id}'),
                ),
              );
            },
          ),
        const SizedBox(height: 15),
        Text(
          '${state.role == DemoRole.girl ? 'Active boys' : 'Available profiles'} · ${people.length}',
          style: const TextStyle(color: AppTokens.muted, fontSize: 12),
        ),
      ],
    );
  }
}

class _ExploreTile extends StatelessWidget {
  const _ExploreTile({required this.person, required this.onTap});
  final Person person;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(person.portrait, fit: BoxFit.cover),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x00302050), Color(0xE6090B18)],
              ),
            ),
          ),
          Positioned(
            left: 12,
            right: 8,
            top: 11,
            child: Align(
              alignment: Alignment.topLeft,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xAA211839),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  child: Text(
                    person.city,
                    style: const TextStyle(fontSize: 10),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 12,
            right: 8,
            bottom: 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${person.name}, ${person.age}',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  person.work,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppTokens.muted, fontSize: 11),
                ),
                const SizedBox(height: 5),
                Text(
                  person.interests.take(2).join(' · '),
                  style: const TextStyle(
                    color: Color(0xFFD9B4FF),
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _DiscoverCard extends StatelessWidget {
  const _DiscoverCard({required this.person, required this.onOpen});
  final Person person;
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onOpen,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(person.portrait, fit: BoxFit.cover),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x00201A37), Color(0xE6090B18)],
              ),
            ),
          ),
          Positioned(
            left: 17,
            top: 17,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xAA25173B),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppTokens.line),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 7,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 14,
                      color: AppTokens.violet,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${person.city} · ${person.distance}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 18,
            right: 18,
            bottom: 18,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${person.name}, ${person.age}',
                  style: const TextStyle(
                    fontSize: 27,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  person.work,
                  style: const TextStyle(color: AppTokens.muted),
                ),
                const SizedBox(height: 7),
                Text(
                  person.bio,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: person.interests
                      .map(
                        (value) => Chip(
                          label: Text(
                            value,
                            style: const TextStyle(fontSize: 10),
                          ),
                          visualDensity: VisualDensity.compact,
                          backgroundColor: const Color(0xAA34224E),
                          side: const BorderSide(color: AppTokens.line),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _CircleAction extends StatelessWidget {
  const _CircleAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Material(
        color: color.withValues(alpha: .14),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 56,
            height: 56,
            child: Icon(icon, color: color, size: 25),
          ),
        ),
      ),
      const SizedBox(height: 4),
      Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );
}

class ProfileDetailScreen extends ConsumerWidget {
  const ProfileDetailScreen({required this.personId, super.key});
  final int personId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final person = personById(personId);
    final state = ref.watch(demoControllerProvider);
    final controller = ref.read(demoControllerProvider.notifier);
    final girl = state.role == DemoRole.girl;
    final canInterest = girl && const [3, 5, 7].contains(person.id);
    final canSee = controller.availablePeople.any(
      (item) => item.id == person.id,
    );
    return PageScroll(
      children: [
        TextButton.icon(
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back),
          label: const Text('Back to explore'),
          style: TextButton.styleFrom(
            alignment: Alignment.centerLeft,
            foregroundColor: AppTokens.muted,
          ),
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(23),
          child: AspectRatio(
            aspectRatio: 1.18,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(person.portrait, fit: BoxFit.cover),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Color(0xDD090B18)],
                    ),
                  ),
                ),
                Positioned(
                  left: 18,
                  bottom: 18,
                  child: Text(
                    '${person.name}, ${person.age}',
                    style: const TextStyle(
                      fontSize: 29,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 15),
        const Eyebrow('FICTIONAL DEMO PROFILE'),
        Text(person.work, style: const TextStyle(color: AppTokens.muted)),
        Text(
          '${person.city} · ${person.distance}',
          style: const TextStyle(color: AppTokens.muted),
        ),
        const SizedBox(height: 14),
        AppCard(child: Text(person.bio)),
        const SizedBox(height: 13),
        Wrap(
          spacing: 7,
          children: person.interests
              .map(
                (value) => Chip(
                  label: Text(value),
                  side: const BorderSide(color: AppTokens.line),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 17),
        if (canSee)
          Wrap(
            spacing: 9,
            runSpacing: 9,
            children: [
              if (canInterest)
                GradientButton(
                  compact: true,
                  label: state.sentInterests.contains(person.id)
                      ? 'Undo interest'
                      : 'Send interest',
                  icon: state.sentInterests.contains(person.id)
                      ? Icons.close
                      : Icons.favorite_border,
                  onPressed: () {
                    controller.toggleInterest(person.id);
                    showLocalMessage(
                      context,
                      state.sentInterests.contains(person.id)
                          ? 'Interest withdrawn · demo only.'
                          : 'Interest sent · demo only.',
                    );
                  },
                ),
              if (girl && !canInterest)
                OutlineButton(
                  label: 'View active boys',
                  onPressed: () => context.go(AppRoutes.calls),
                ),
              if (!girl)
                GradientButton(
                  compact: true,
                  label: 'Like',
                  icon: Icons.favorite_border,
                  onPressed: () {
                    controller.like(person.id);
                    showLocalMessage(context, 'Saved to Likes · demo only.');
                  },
                ),
              if (!girl)
                OutlineButton(
                  label: 'Video intro',
                  icon: Icons.videocam_outlined,
                  onPressed: () => _callPrompt(
                    context,
                    person,
                    state.walletCoins,
                    controller.callRate(person.id),
                  ),
                ),
              OutlineButton(
                label: 'Message',
                icon: Icons.chat_bubble_outline,
                onPressed: () =>
                    context.go(AppNavigation.conversation(person.id)),
              ),
            ],
          ),
        const SizedBox(height: 15),
        OutlineButton(
          label: 'Report or block this fictional profile',
          icon: Icons.shield_outlined,
          onPressed: () async {
            final action = await showModalBottomSheet<String>(
              context: context,
              backgroundColor: AppTokens.surface,
              builder: (context) => SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      leading: const Icon(
                        Icons.report_outlined,
                        color: AppTokens.gold,
                      ),
                      title: const Text('Report this profile'),
                      subtitle: const Text('Saved as a local demo report'),
                      onTap: () => Navigator.pop(context, 'report'),
                    ),
                    ListTile(
                      leading: const Icon(Icons.block, color: AppTokens.danger),
                      title: Text('Block ${person.name}'),
                      subtitle: const Text('Hide this profile on this device'),
                      onTap: () => Navigator.pop(context, 'block'),
                    ),
                  ],
                ),
              ),
            );
            if (action == 'report' && context.mounted) {
              controller.report(person.id);
              showLocalMessage(
                context,
                'Report saved locally · no moderation team is notified.',
              );
            }
            if (action == 'block' && context.mounted) {
              final yes = await showConfirmDialog(
                context,
                title: 'Block ${person.name}?',
                message:
                    'This removes the sample profile from discovery on this device.',
                confirm: 'Block profile',
              );
              if (yes == true) {
                controller.block(person.id);
                if (context.mounted) {
                  context.pop();
                  showLocalMessage(context, 'Profile blocked locally.');
                }
              }
            }
          },
        ),
      ],
    );
  }
}

class LikesScreen extends ConsumerWidget {
  const LikesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(demoControllerProvider);
    final people = state.likes
        .map(personById)
        .where((person) => !state.blocked.contains(person.id))
        .toList();
    return PageScroll(
      children: [
        const PageHeading(
          eyebrow: 'PEOPLE YOU LIKED',
          title: 'Your likes',
          subtitle: 'Profiles saved during your discovery.',
        ),
        const StateNote(
          icon: Icons.favorite_border,
          title: 'Mutual sparks are simulated',
          message:
              'A few selected demo profiles create a sample match when liked.',
        ),
        const SizedBox(height: 15),
        if (people.isEmpty)
          const StateNote(
            icon: Icons.people_outline,
            title: 'No likes yet',
            message: 'Explore profiles and tap Like to save a local sample.',
          ),
        ...people.map(
          (person) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _PersonRow(
              person: person,
              trailing: state.matches.contains(person.id) ? 'Matched' : 'Liked',
              onTap: () => context.push(AppNavigation.profile(person.id)),
            ),
          ),
        ),
      ],
    );
  }
}

class MatchesScreen extends ConsumerWidget {
  const MatchesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(demoControllerProvider);
    final people = state.matches
        .map(personById)
        .where((person) => !state.blocked.contains(person.id))
        .toList();
    return PageScroll(
      children: [
        PageHeading(
          eyebrow: 'MEANINGFUL CONNECTIONS',
          title: 'Your matches',
          subtitle:
              '${people.length} simulated matches · no real people are connected.',
        ),
        const StateNote(
          icon: Icons.chat_outlined,
          title: 'Say hello when it feels right',
          message: 'Messages are stored locally and are not delivered.',
        ),
        const SizedBox(height: 14),
        if (people.isEmpty)
          const StateNote(
            icon: Icons.favorite_border,
            title: 'No matches yet',
            message: 'Some sample profiles become a match when liked.',
          ),
        ...people.map(
          (person) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _PersonRow(
              person: person,
              trailing: 'Say hello',
              onTap: () => context.go(AppNavigation.conversation(person.id)),
            ),
          ),
        ),
      ],
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({
    required this.person,
    required this.trailing,
    required this.onTap,
  });
  final Person person;
  final String trailing;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => AppCard(
    onTap: onTap,
    child: Row(
      children: [
        ProfileAvatar(person: person, size: 49),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${person.name}, ${person.age}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              Text(
                '${person.city} · Fictional profile',
                style: const TextStyle(color: AppTokens.muted, fontSize: 11),
              ),
            ],
          ),
        ),
        Text(
          trailing,
          style: const TextStyle(
            color: AppTokens.violet,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 4),
        const Icon(Icons.chevron_right, color: AppTokens.dim),
      ],
    ),
  );
}
