import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/constants/app_tokens.dart';
import '../../../../core/text/date_text.dart';
import '../../../../core/text/english_text.dart';
import '../../../../core/navigation/app_navigation.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../calls/data/call_models.dart';
import '../../../calls/presentation/widgets/call_flow.dart';
import '../../../calls/presentation/widgets/peer_avatar.dart';
import '../../../chat/presentation/widgets/open_conversation.dart';
import '../../../profile/domain/entities/demo_state.dart';
import '../../../safety/presentation/widgets/report_member.dart';
import '../../../stories/presentation/state/story_providers.dart';
import '../../../profile/presentation/state/demo_controller.dart';
import '../../data/discovery_models.dart';
import '../state/discovery_providers.dart';
import '../widgets/member_photo.dart';

bool _isGirl(WidgetRef ref) => ref.watch(
  demoControllerProvider.select((state) => state.role == DemoRole.girl),
);

/// Places a direct call to a member opened from discovery or a profile.
Future<void> callMember(
  BuildContext context,
  WidgetRef ref,
  MemberProfile person,
  CallType type,
) {
  final rate = type == CallType.video ? person.videoRate : person.audioRate;
  return startOutgoingCall(
    context,
    ref,
    type: type,
    target: CallTarget.callee(person.id),
    peerName: person.name,
    peerPhoto: person.photo,
    peerAge: person.age,
    rate: rate != null && rate > 0 ? rate : null,
    free: rate == 0,
  );
}

/// Shown when the server refuses discovery (403) because the member's own
/// profile has no date of birth or city yet.
class _CompleteProfileNote extends StatelessWidget {
  const _CompleteProfileNote();
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      StateNote(
        icon: Icons.person_outline,
        title: 'Complete your profile',
        message:
            'Add your date of birth and city to discover people, chat and see stories.',
      ),
      const SizedBox(height: 10),
      OutlineButton(
        label: 'Edit profile',
        icon: Icons.edit_outlined,
        onPressed: () => context.go(AppRoutes.editProfile),
      ),
    ],
  );
}

class _ErrorNote extends StatelessWidget {
  const _ErrorNote({
    required this.title,
    required this.message,
    required this.onRetry,
  });
  final String title;
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      StateNote(icon: Icons.lock_outline, title: title, message: message),
      const SizedBox(height: 8),
      OutlineButton(label: 'Retry', icon: Icons.refresh, onPressed: onRetry),
    ],
  );
}

class DiscoverScreen extends ConsumerStatefulWidget {
  const DiscoverScreen({super.key});
  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends ConsumerState<DiscoverScreen> {
  final _page = PageController();
  final Set<int> _passed = {};
  int _current = 0;
  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _toast(String message) => showLocalMessage(context, message);

  Future<void> _toggleInterest(MemberProfile person, bool interested) async {
    final error = await ref
        .read(interactionsProvider.notifier)
        .set(person.id, InteractionType.interest, !interested);
    if (!mounted) return;
    _toast(
      error ??
          (interested
              ? 'Interest withdrawn.'
              : EnglishText.instance.t('discovery.toast.interest_sent', {
                  'name': person.name,
                })),
    );
  }

  Future<void> _like(MemberProfile person, bool liked) async {
    if (liked) {
      _toast(
        EnglishText.instance.t('discovery.toast.already_liked', {
          'name': person.name,
        }),
      );
      return;
    }
    final error = await ref
        .read(interactionsProvider.notifier)
        .set(person.id, InteractionType.like, true);
    if (!mounted) return;
    _toast(
      error ??
          EnglishText.instance.t('discovery.toast.saved_to_likes', {
            'name': person.name,
          }),
    );
  }

  void _call(MemberProfile person) {
    if (person.canVideo) {
      callMember(context, ref, person, CallType.video);
    } else if (person.canAudio) {
      callMember(context, ref, person, CallType.audio);
    } else {
      _toast(
        EnglishText.instance.t('discovery.toast.not_taking_calls', {
          'name': person.name,
        }),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final explore = ref.watch(exploreControllerProvider(ExploreScope.discover));
    final girl = _isGirl(ref);
    final people = explore.items
        .where((person) => !_passed.contains(person.id))
        .toList();
    if (_current >= people.length) _current = 0;

    if (explore.loading && explore.items.isEmpty) {
      return PageScroll(
        children: [
          PageHeading(
            eyebrow: 'DISCOVER',
            title: 'Find your spark',
            subtitle: 'Swipe through people you can connect with.',
          ),
          const LoadingSkeleton(height: 360, radius: 24),
        ],
      );
    }
    if (explore.profileIncomplete) {
      return PageScroll(
        children: [
          PageHeading(
            eyebrow: 'DISCOVER',
            title: 'Find your spark',
            subtitle: 'Swipe through people you can connect with.',
          ),
          const _CompleteProfileNote(),
        ],
      );
    }
    if (explore.error != null && explore.items.isEmpty) {
      return PageScroll(
        children: [
          PageHeading(
            eyebrow: 'DISCOVER',
            title: 'Find your spark',
            subtitle: 'Swipe through people you can connect with.',
          ),
          _ErrorNote(
            title: EnglishText.instance.t(
              'discovery.discover.profiles_unavailable',
            ),
            message: explore.error!,
            onRetry: () => ref
                .read(exploreControllerProvider(ExploreScope.discover).notifier)
                .refresh(),
          ),
        ],
      );
    }
    if (people.isEmpty) {
      if (explore.hasMore && !explore.loadingMore) {
        // Everything loaded so far was passed; fetch the next page.
        Future<void>.microtask(
          () => ref
              .read(exploreControllerProvider(ExploreScope.discover).notifier)
              .loadMore(),
        );
      }
      return PageScroll(
        children: [
          PageHeading(
            eyebrow: 'MEET YOUR VIBE',
            title: 'Discover people',
            subtitle: EnglishText.instance.t(
              'discovery.discover.done_subtitle',
            ),
          ),
          StateNote(
            icon: Icons.check_circle_outline,
            title: 'You are all caught up',
            message: EnglishText.instance.t(
              'discovery.discover.caught_up_message',
            ),
          ),
          const SizedBox(height: 14),
          OutlineButton(
            label: EnglishText.instance.t(
              'discovery.discover.explore_profiles',
            ),
            onPressed: () => context.go(AppRoutes.explore),
          ),
        ],
      );
    }
    final person = people[_current];
    final flags = ref.watch(interactionsProvider)[person.id];
    final detail = ref.watch(profileDetailProvider(person.id)).valueOrNull;
    final interested = flags?.interested ?? detail?.interestSent ?? false;
    final liked = flags?.liked ?? detail?.liked ?? false;
    return PageScroll(
      children: [
        PageHeading(
          eyebrow: 'DISCOVER',
          title: 'Find your spark',
          subtitle: 'Swipe through people you can connect with.',
        ),
        SizedBox(
          height: MediaQuery.sizeOf(context).height * .53,
          child: PageView.builder(
            controller: _page,
            itemCount: people.length,
            onPageChanged: (value) {
              setState(() => _current = value);
              if (value >= people.length - 2) {
                ref
                    .read(
                      exploreControllerProvider(ExploreScope.discover).notifier,
                    )
                    .loadMore();
              }
            },
            itemBuilder: (context, index) => _DiscoverCard(
              person: people[index],
              onOpen: () => context.push(
                AppNavigation.profile(people[index].id),
                extra: people[index],
              ),
            ),
          ),
        ),
        const SizedBox(height: 13),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (girl)
              _CircleAction(
                icon: interested ? Icons.close : Icons.favorite_border,
                label: interested ? 'Undo' : 'Interest',
                color: AppTokens.pink,
                onTap: () => _toggleInterest(person, interested),
              )
            else ...[
              _CircleAction(
                icon: Icons.close,
                label: 'Pass',
                color: AppTokens.muted,
                onTap: () {
                  setState(() {
                    _passed.add(person.id);
                    // The next card slides into this position.
                    if (_current >= people.length - 1) {
                      _current = people.length > 1 ? people.length - 2 : 0;
                    }
                  });
                  _toast(
                    EnglishText.instance.t('discovery.toast.skipped', {
                      'name': person.name,
                    }),
                  );
                },
              ),
              const SizedBox(width: 26),
              _CircleAction(
                icon: Icons.favorite,
                label: 'Like',
                color: AppTokens.pink,
                onTap: () => _like(person, liked),
              ),
              const SizedBox(width: 26),
              _CircleAction(
                icon: Icons.videocam_outlined,
                label: 'Call',
                color: AppTokens.violet,
                onTap: () => _call(person),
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
        StateNote(
          icon: Icons.shield_outlined,
          title: 'Be kind and stay safe',
          message:
              'Likes and interests are sent to the member. You can block a profile from its page at any time.',
        ),
      ],
    );
  }
}

class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});
  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  ExploreController get _controller =>
      ref.read(exploreControllerProvider(ExploreScope.explore).notifier);

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      final filters = ref
          .read(exploreControllerProvider(ExploreScope.explore))
          .filters;
      _controller.setFilters(filters.copyWith(query: value));
    });
  }

  /// 'All' is the filter's "no filter" value (it is never sent to the API), so
  /// only its label is translated.
  String _optionLabel(BuildContext context, String value) =>
      value == 'All' ? 'All' : value;

  List<String> _options(List<String> available, String selected) => [
    'All',
    ...available,
    if (selected != 'All' && !available.contains(selected)) selected,
  ];

  @override
  Widget build(BuildContext context) {
    final explore = ref.watch(exploreControllerProvider(ExploreScope.explore));
    final girl = _isGirl(ref);
    final people = explore.items;
    final cities = _options(explore.cities, explore.filters.city);
    final interests = _options(explore.interests, explore.filters.interest);
    return PageScroll(
      children: [
        PageHeading(
          eyebrow: 'MEET YOUR VIBE',
          title: 'Explore people',
          subtitle: 'Search profiles and discover shared interests.',
        ),
        TextField(
          onChanged: _onSearch,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: 'Search by name, city or interest',
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                value: explore.filters.city,
                isExpanded: true,
                decoration: InputDecoration(labelText: 'City'),
                items: cities
                    .map(
                      (v) => DropdownMenuItem(
                        value: v,
                        child: Text(_optionLabel(context, v)),
                      ),
                    )
                    .toList(),
                onChanged: (v) => _controller.setFilters(
                  explore.filters.copyWith(city: v ?? 'All'),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DropdownButtonFormField<String>(
                value: explore.filters.interest,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: EnglishText.instance.t(
                    'discovery.explore.interest',
                  ),
                ),
                items: interests
                    .map(
                      (v) => DropdownMenuItem(
                        value: v,
                        child: Text(_optionLabel(context, v)),
                      ),
                    )
                    .toList(),
                onChanged: (v) => _controller.setFilters(
                  explore.filters.copyWith(interest: v ?? 'All'),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilterChip(
            avatar: const Icon(Icons.bolt, size: 16),
            label: const Text('Online now'),
            tooltip: 'Show only members who are online now',
            selected: explore.filters.onlineOnly,
            materialTapTargetSize: MaterialTapTargetSize.padded,
            onSelected: (value) => _controller.setFilters(
              explore.filters.copyWith(onlineOnly: value),
            ),
          ),
        ),
        const SizedBox(height: 7),
        if (explore.loading && people.isEmpty)
          const LoadingSkeleton(height: 240, radius: 20)
        else if (explore.profileIncomplete)
          const _CompleteProfileNote()
        else if (explore.error != null && people.isEmpty)
          _ErrorNote(
            title: EnglishText.instance.t(
              'discovery.discover.profiles_unavailable',
            ),
            message: explore.error!,
            onRetry: _controller.refresh,
          )
        else if (people.isEmpty &&
            explore.filters.onlineOnly &&
            explore.filters.query.trim().isEmpty)
          StateNote(
            icon: Icons.bolt,
            title: 'Nobody is online right now',
            message:
                'Members appear here as soon as they come online. Check back soon, or explore every profile.',
          )
        else if (people.isEmpty)
          StateNote(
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
                  onTap: () => context.push(
                    AppNavigation.profile(people[i].id),
                    extra: people[i],
                  ),
                ),
              );
            },
          ),
        if (explore.hasMore && people.isNotEmpty) ...[
          const SizedBox(height: 12),
          OutlineButton(
            label: explore.loadingMore ? 'Loading…' : 'Load more',
            onPressed: explore.loadingMore ? null : _controller.loadMore,
          ),
        ],
        if (explore.error != null && people.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              explore.error!,
              style: const TextStyle(color: AppTokens.danger, fontSize: 12),
            ),
          ),
        const SizedBox(height: 15),
        Text(
          EnglishText.instance.t(
            girl
                ? 'discovery.explore.total_boys'
                : 'discovery.explore.total_profiles',
            {'total': explore.total},
          ),
          style: const TextStyle(color: AppTokens.muted, fontSize: 12),
        ),
      ],
    );
  }
}

class _ExploreTile extends StatelessWidget {
  const _ExploreTile({required this.person, required this.onTap});
  final MemberProfile person;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: EnglishText.instance.t('discovery.explore.open_profile', {
      'name': person.title,
    }),
    child: GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          fit: StackFit.expand,
          children: [
            MemberPhoto(name: person.name, photoUrl: person.photo),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00302050), Color(0xE6090B18)],
                ),
              ),
            ),
            if (person.city.isNotEmpty)
              PositionedDirectional(
                start: 12,
                end: 8,
                top: 11,
                child: Align(
                  alignment: AlignmentDirectional.topStart,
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
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 10),
                      ),
                    ),
                  ),
                ),
              ),
            PositionedDirectional(
              start: 12,
              end: 8,
              bottom: 12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    person.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (person.work.isNotEmpty)
                    Text(
                      person.work,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTokens.muted,
                        fontSize: 11,
                      ),
                    ),
                  const SizedBox(height: 5),
                  Text(
                    person.interests.take(2).join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
    ),
  );
}

class _DiscoverCard extends StatelessWidget {
  const _DiscoverCard({required this.person, required this.onOpen});
  final MemberProfile person;
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onOpen,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(
        fit: StackFit.expand,
        children: [
          MemberPhoto(name: person.name, photoUrl: person.photo),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x00201A37), Color(0xE6090B18)],
              ),
            ),
          ),
          if (person.city.isNotEmpty)
            PositionedDirectional(
              start: 17,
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
                        person.city,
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
          PositionedDirectional(
            start: 18,
            end: 18,
            bottom: 18,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  person.title,
                  style: const TextStyle(
                    fontSize: 27,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (person.work.isNotEmpty)
                  Text(
                    person.work,
                    style: const TextStyle(color: AppTokens.muted),
                  ),
                if (person.bio.isNotEmpty) ...[
                  const SizedBox(height: 7),
                  Text(
                    person.bio,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13),
                  ),
                ],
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
  const ProfileDetailScreen({required this.personId, this.seed, super.key});
  final int personId;

  /// The explore result this profile was opened from, if any. It carries the
  /// call availability and rates that the detail endpoint does not return.
  final MemberProfile? seed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(profileDetailProvider(personId));
    final loaded = detail.valueOrNull;
    final person = loaded?.profile.withCallInfoFrom(seed) ?? seed;
    final back = TextButton.icon(
      onPressed: () =>
          context.canPop() ? context.pop() : context.go(AppRoutes.explore),
      icon: const Icon(Icons.arrow_back),
      label: Text('Back to explore'),
      style: TextButton.styleFrom(
        alignment: AlignmentDirectional.centerStart,
        foregroundColor: AppTokens.muted,
      ),
    );
    if (person == null) {
      return PageScroll(
        children: [
          back,
          if (detail.hasError)
            _ErrorNote(
              title: 'Profile unavailable',
              message: detail.error is Exception
                  ? '${detail.error}'
                  : 'This profile could not be loaded.',
              onRetry: () => ref.invalidate(profileDetailProvider(personId)),
            )
          else
            const LoadingSkeleton(height: 260, radius: 23),
        ],
      );
    }
    final girl = _isGirl(ref);
    final flags = ref.watch(interactionsProvider)[person.id];
    final liked = flags?.liked ?? loaded?.liked ?? false;
    final interested = flags?.interested ?? loaded?.interestSent ?? false;
    final following =
        flags?.following ??
        // The story feed is the only place the server reports follows.
        (ref.exists(storiesProvider) &&
            (ref
                    .read(storiesProvider)
                    .valueOrNull
                    ?.feed
                    .any(
                      (story) =>
                          story.author.id == person.id && story.isFollowing,
                    ) ??
                false));
    final interactions = ref.read(interactionsProvider.notifier);

    Future<void> toggle(
      InteractionType type,
      bool current,
      String on,
      String off,
    ) async {
      final error = await interactions.set(person.id, type, !current);
      if (context.mounted) {
        showLocalMessage(context, error ?? (current ? off : on));
      }
    }

    // The member is hidden from discovery now, so drop them from the lists and
    // leave their profile.
    void leaveBlockedProfile() {
      for (final scope in ExploreScope.values) {
        ref.invalidate(exploreControllerProvider(scope));
      }
      ref.invalidate(activeProfilesProvider);
      context.canPop() ? context.pop() : context.go(AppRoutes.explore);
    }

    return PageScroll(
      children: [
        back,
        ClipRRect(
          borderRadius: BorderRadius.circular(23),
          child: AspectRatio(
            aspectRatio: 1.18,
            child: Stack(
              fit: StackFit.expand,
              children: [
                MemberPhoto(name: person.name, photoUrl: person.photo),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Color(0xDD090B18)],
                    ),
                  ),
                ),
                PositionedDirectional(
                  start: 18,
                  bottom: 18,
                  child: Text(
                    person.title,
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
        Eyebrow(
          EnglishText.instance.t(
            person.verified
                ? 'discovery.profile.verified'
                : 'discovery.profile.member',
          ),
        ),
        if (person.work.isNotEmpty)
          Text(person.work, style: const TextStyle(color: AppTokens.muted)),
        if (person.city.isNotEmpty)
          Text(person.city, style: const TextStyle(color: AppTokens.muted)),
        const SizedBox(height: 14),
        AppCard(
          child: Text(
            person.bio.isEmpty
                ? 'This member has not added an introduction yet.'
                : person.bio,
            style: person.bio.isEmpty
                ? const TextStyle(color: AppTokens.muted)
                : null,
          ),
        ),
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
        Wrap(
          spacing: 9,
          runSpacing: 9,
          children: [
            if (girl)
              GradientButton(
                compact: true,
                label: interested ? 'Undo interest' : 'Send interest',
                icon: interested ? Icons.close : Icons.favorite_border,
                onPressed: () => toggle(
                  InteractionType.interest,
                  interested,
                  EnglishText.instance.t('discovery.toast.interest_sent', {
                    'name': person.name,
                  }),
                  'Interest withdrawn.',
                ),
              )
            else
              GradientButton(
                compact: true,
                label: liked ? 'Liked' : 'Like',
                icon: liked ? Icons.favorite : Icons.favorite_border,
                onPressed: () => toggle(
                  InteractionType.like,
                  liked,
                  'Saved to Likes.',
                  'Removed from Likes.',
                ),
              ),
            if (!girl && person.canVideo)
              OutlineButton(
                label: 'Video intro',
                icon: Icons.videocam_outlined,
                onPressed: () =>
                    callMember(context, ref, person, CallType.video),
              ),
            if (!girl && person.canAudio)
              OutlineButton(
                label: 'Audio call',
                icon: Icons.call_outlined,
                onPressed: () =>
                    callMember(context, ref, person, CallType.audio),
              ),
            if (person.canChat)
              OutlineButton(
                label: 'Message',
                icon: Icons.chat_bubble_outline,
                onPressed: () => openConversationWith(context, ref, person.id),
              ),
            OutlineButton(
              label: following ? 'Following' : 'Follow',
              icon: following ? Icons.check : Icons.person_add_alt,
              onPressed: () => toggle(
                InteractionType.follow,
                following,
                EnglishText.instance.t('discovery.toast.followed', {
                  'name': person.name,
                }),
                EnglishText.instance.t('discovery.toast.unfollowed', {
                  'name': person.name,
                }),
              ),
            ),
          ],
        ),
        const SizedBox(height: 15),
        OutlineButton(
          label: 'Report or block this profile',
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
                      title: Text(
                        EnglishText.instance.t(
                          'discovery.profile.report_title',
                        ),
                      ),
                      subtitle: Text(
                        EnglishText.instance.t(
                          'discovery.profile.report_subtitle',
                        ),
                      ),
                      onTap: () => Navigator.pop(context, 'report'),
                    ),
                    ListTile(
                      leading: const Icon(Icons.block, color: AppTokens.danger),
                      title: Text(
                        EnglishText.instance.t(
                          'discovery.profile.block_title',
                          {'name': person.name},
                        ),
                      ),
                      subtitle: Text(
                        EnglishText.instance.t(
                          'discovery.profile.block_subtitle',
                        ),
                      ),
                      onTap: () => Navigator.pop(context, 'block'),
                    ),
                  ],
                ),
              ),
            );
            if (action == 'report' && context.mounted) {
              final blocked = await reportMember(
                context,
                ref,
                userId: person.id,
                name: person.name,
              );
              if (blocked == true && context.mounted) leaveBlockedProfile();
            }
            if (action == 'block' && context.mounted) {
              final yes = await showConfirmDialog(
                context,
                title: EnglishText.instance.t(
                  'discovery.profile.block_confirm_title',
                  {'name': person.name},
                ),
                message: EnglishText.instance.t(
                  'discovery.profile.block_confirm_message',
                ),
                confirm: EnglishText.instance.t(
                  'discovery.profile.block_confirm',
                ),
              );
              if (yes != true || !context.mounted) return;
              final error = await interactions.set(
                person.id,
                InteractionType.block,
                true,
              );
              if (!context.mounted) return;
              if (error != null) {
                showLocalMessage(context, error);
                return;
              }
              leaveBlockedProfile();
              showLocalMessage(
                context,
                EnglishText.instance.t('discovery.toast.blocked', {
                  'name': person.name,
                }),
              );
            }
          },
        ),
      ],
    );
  }
}

/// "Liked you": members who liked the signed-in member or showed interest in
/// them, newest first (the website's /likes). Tapping a card opens the
/// profile, where the member can like them back, chat or call.
class LikesScreen extends ConsumerStatefulWidget {
  const LikesScreen({super.key});
  @override
  ConsumerState<LikesScreen> createState() => _LikesScreenState();
}

class _LikesScreenState extends ConsumerState<LikesScreen> {
  final _search = TextEditingController();
  Timer? _debounce;

  LikesReceivedController get _controller =>
      ref.read(likesReceivedProvider.notifier);

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) _controller.setQuery(value);
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _search.clear();
    setState(() {});
    _controller.setQuery('');
  }

  @override
  Widget build(BuildContext context) {
    final likes = ref.watch(likesReceivedProvider);
    final query = likes.query.trim();
    return PageScroll(
      onRefresh: _controller.refresh,
      children: [
        PageHeading(
          eyebrow: 'WHO LIKES YOU',
          title: 'Liked you',
          subtitle:
              'People who liked you or showed interest in you, newest first. Open a profile to like them back, chat or call.',
        ),
        TextField(
          controller: _search,
          onChanged: _onSearch,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: 'Search by name or city...',
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close),
                    onPressed: _clearSearch,
                  ),
          ),
        ),
        const SizedBox(height: 12),
        if (likes.loading && likes.items.isEmpty)
          const _ListSkeleton()
        else if (likes.profileIncomplete)
          const _CompleteProfileNote()
        else if (likes.error != null)
          _ErrorNote(
            title: 'Likes could not be loaded',
            message: likes.error!,
            onRetry: _controller.refresh,
          )
        else if (likes.isEmpty && query.isNotEmpty) ...[
          StateNote(
            icon: Icons.search_off,
            title: 'No one found',
            message: 'Nobody who liked you matches “$query”.',
          ),
          const SizedBox(height: 10),
          OutlineButton(
            label: 'Clear search',
            icon: Icons.close,
            onPressed: _clearSearch,
          ),
        ] else if (likes.isEmpty) ...[
          StateNote(
            icon: Icons.favorite_border,
            title: 'No likes yet',
            message:
                'When someone likes you or shows interest in you, they’ll appear here. A complete profile with a clear photo helps.',
          ),
          const SizedBox(height: 10),
          OutlineButton(
            label: 'Explore people',
            icon: Icons.explore_outlined,
            onPressed: () => context.go(AppRoutes.explore),
          ),
        ],
        ...likes.items.map(
          (like) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _LikedYouRow(
              like: like,
              onTap: () => context.push(
                AppNavigation.profile(like.profile.id),
                extra: like.profile,
              ),
            ),
          ),
        ),
        if (likes.items.isNotEmpty)
          _MoreFooter(
            shown: likes.items.length,
            total: likes.total,
            noun: 'people',
            hasMore: likes.hasMore,
            loadingMore: likes.loadingMore,
            error: likes.moreError,
            onLoadMore: _controller.loadMore,
          ),
      ],
    );
  }
}

class _LikedYouRow extends StatelessWidget {
  const _LikedYouRow({required this.like, required this.onTap});
  final ReceivedLike like;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final person = like.profile;
    final when = timeAgo(like.receivedAt);
    final place = person.city.isEmpty ? 'India' : person.city;
    final reason = like.reason;
    return Semantics(
      button: true,
      label:
          'View ${person.title}. ${reason.replaceFirst(RegExp(r'^[♥✦]\s*'), '')}${when.isEmpty ? '' : ', $when'}',
      excludeSemantics: true,
      child: AppCard(
        onTap: onTap,
        child: Row(
          children: [
            PeerAvatar(name: person.name, photoUrl: person.photo, size: 49),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    person.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    when.isEmpty ? place : '$place · $when',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppTokens.muted,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    reason,
                    style: TextStyle(
                      color: like.likedBack ? AppTokens.pink : AppTokens.violet,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppTokens.dim),
          ],
        ),
      ),
    );
  }
}

enum _MatchesTab { mutual, liked }

/// Matches (the website's /matches): "Matches" lists members who like the
/// signed-in member back (`mutual_only`), "You liked" everyone they liked or
/// showed interest in (`favorites_only`).
class MatchesScreen extends ConsumerStatefulWidget {
  const MatchesScreen({super.key});
  @override
  ConsumerState<MatchesScreen> createState() => _MatchesScreenState();
}

class _MatchesScreenState extends ConsumerState<MatchesScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  _MatchesTab _tab = _MatchesTab.mutual;
  final Set<int> _pending = {};

  ExploreScope get _scope => _tab == _MatchesTab.mutual
      ? ExploreScope.matches
      : ExploreScope.favorites;

  ExploreController get _controller =>
      ref.read(exploreControllerProvider(_scope).notifier);

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _applySearch() {
    final filters = ref.read(exploreControllerProvider(_scope)).filters;
    if (filters.query != _search.text) {
      _controller.setFilters(filters.copyWith(query: _search.text));
    }
  }

  void _onSearch(String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) _applySearch();
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _search.clear();
    setState(() {});
    _applySearch();
  }

  void _selectTab(_MatchesTab tab) {
    if (tab == _tab) return;
    _debounce?.cancel();
    setState(() => _tab = tab);
    // Each tab keeps its own list; bring its search in line with the field.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _applySearch();
    });
  }

  Future<void> _toggleInterest(MemberProfile person) async {
    if (_pending.contains(person.id)) return;
    final flags = ref.read(interactionsProvider)[person.id];
    final liked = flags?.liked ?? person.liked ?? true;
    final interestSent = flags?.interested ?? person.interestSent ?? false;
    final interested = liked || interestSent;
    setState(() => _pending.add(person.id));
    final error = await ref
        .read(interactionsProvider.notifier)
        .setInterested(
          person,
          liked: liked,
          interestSent: interestSent,
          interested: !interested,
        );
    if (!mounted) return;
    setState(() => _pending.remove(person.id));
    if (error != null) {
      showLocalMessage(context, error);
      return;
    }
    // Matches lists only people you like: once withdrawn, the member leaves.
    if (interested) _controller.remove(person.id);
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(exploreControllerProvider(_scope));
    final people = list.items;
    final mutual = _tab == _MatchesTab.mutual;
    final query = list.filters.query.trim();
    return PageScroll(
      onRefresh: _controller.refresh,
      children: [
        PageHeading(
          eyebrow: 'YOUR CONNECTIONS',
          title: 'Matches',
          subtitle: mutual
              ? 'People who like you back. The interest is mutual, so say hello.'
              : 'Everyone you liked or showed interest in.',
        ),
        SegmentedButton<_MatchesTab>(
          segments: const [
            ButtonSegment(
              value: _MatchesTab.mutual,
              icon: Icon(Icons.handshake_outlined),
              label: Text('Matches'),
            ),
            ButtonSegment(
              value: _MatchesTab.liked,
              icon: Icon(Icons.favorite_border),
              label: Text('You liked'),
            ),
          ],
          selected: {_tab},
          showSelectedIcon: false,
          onSelectionChanged: (value) => _selectTab(value.first),
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton.icon(
            onPressed: () => context.go(AppRoutes.likes),
            icon: const Icon(Icons.arrow_forward, size: 16),
            label: const Text('See who liked you'),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          ),
        ),
        TextField(
          controller: _search,
          onChanged: _onSearch,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: 'Search your matches...',
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close),
                    onPressed: _clearSearch,
                  ),
          ),
        ),
        const SizedBox(height: 12),
        if (list.loading && people.isEmpty)
          const _ListSkeleton()
        else if (list.profileIncomplete)
          const _CompleteProfileNote()
        else if (list.error != null && people.isEmpty)
          _ErrorNote(
            title: 'Profiles could not be loaded',
            message: list.error!,
            onRetry: _controller.refresh,
          )
        else if (people.isEmpty && query.isNotEmpty) ...[
          StateNote(
            icon: Icons.search_off,
            title: 'No matches found',
            message:
                'Nothing matches “$query”. Try another name, city or interest, or clear a filter.',
          ),
          const SizedBox(height: 10),
          OutlineButton(
            label: 'Clear search',
            icon: Icons.close,
            onPressed: _clearSearch,
          ),
        ] else if (people.isEmpty) ...[
          StateNote(
            icon: mutual ? Icons.handshake_outlined : Icons.favorite_border,
            title: mutual ? 'No matches yet' : 'You haven’t liked anyone yet',
            message: mutual
                ? 'When someone you like likes you back, they appear here. Like someone who already liked you to match straight away.'
                : 'Explore profiles and like someone to see them here.',
          ),
          const SizedBox(height: 10),
          if (mutual)
            OutlineButton(
              label: 'See who liked you',
              icon: Icons.favorite_border,
              onPressed: () => context.go(AppRoutes.likes),
            )
          else
            OutlineButton(
              label: 'Explore profiles',
              icon: Icons.explore_outlined,
              onPressed: () => context.go(AppRoutes.explore),
            ),
        ],
        ...people.map((person) {
          final flags = ref.watch(interactionsProvider)[person.id];
          final interested =
              (flags?.liked ?? person.liked ?? true) ||
              (flags?.interested ?? person.interestSent ?? false);
          final pending = _pending.contains(person.id);
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _PersonRow(
              person: person,
              trailing: mutual ? 'Match' : 'Liked',
              onTap: () =>
                  context.push(AppNavigation.profile(person.id), extra: person),
              action: IconButton(
                onPressed: pending ? null : () => _toggleInterest(person),
                tooltip: interested
                    ? 'Withdraw interest in ${person.name}'
                    : 'Show interest in ${person.name}',
                isSelected: interested,
                icon: Icon(
                  interested ? Icons.favorite : Icons.favorite_border,
                  color: AppTokens.pink,
                ),
              ),
            ),
          );
        }),
        if (people.isNotEmpty)
          _MoreFooter(
            shown: people.length,
            total: list.total,
            noun: 'matches',
            hasMore: list.hasMore,
            loadingMore: list.loadingMore,
            error: list.error,
            onLoadMore: _controller.loadMore,
          ),
      ],
    );
  }
}

/// "Showing 24 of 60 …", Load more, and a retry when the next page failed.
class _MoreFooter extends StatelessWidget {
  const _MoreFooter({
    required this.shown,
    required this.total,
    required this.noun,
    required this.hasMore,
    required this.loadingMore,
    required this.error,
    required this.onLoadMore,
  });
  final int shown;
  final int total;
  final String noun;
  final bool hasMore;
  final bool loadingMore;
  final String? error;
  final VoidCallback onLoadMore;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (error != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            error!,
            style: const TextStyle(color: AppTokens.danger, fontSize: 12),
          ),
        ),
      if (hasMore) ...[
        Text(
          'Showing $shown of $total $noun',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppTokens.muted, fontSize: 12),
        ),
        const SizedBox(height: 8),
        OutlineButton(
          label: loadingMore
              ? 'Loading…'
              : error != null
              ? 'Try again'
              : 'Load more',
          onPressed: loadingMore ? null : onLoadMore,
        ),
      ],
    ],
  );
}

class _ListSkeleton extends StatelessWidget {
  const _ListSkeleton();
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading',
    child: const Column(
      children: [
        LoadingSkeleton(height: 72, radius: 22),
        SizedBox(height: 10),
        LoadingSkeleton(height: 72, radius: 22),
        SizedBox(height: 10),
        LoadingSkeleton(height: 72, radius: 22),
      ],
    ),
  );
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({
    required this.person,
    required this.trailing,
    required this.onTap,
    this.action,
  });
  final MemberProfile person;
  final String trailing;
  final VoidCallback onTap;
  final Widget? action;
  @override
  Widget build(BuildContext context) => AppCard(
    onTap: onTap,
    child: Row(
      children: [
        PeerAvatar(name: person.name, photoUrl: person.photo, size: 49),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                person.title,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              if (person.city.isNotEmpty)
                Text(
                  person.city,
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
        if (action != null) action!,
        const SizedBox(width: 4),
        const Icon(Icons.chevron_right, color: AppTokens.dim),
      ],
    ),
  );
}
