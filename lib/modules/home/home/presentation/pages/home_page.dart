import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../calls/domain/entities/call_record.dart';
import '../../../../calls/domain/entities/call_target.dart';
import '../../../../calls/live_call/presentation/start_call.dart';
import '../../../../discovery/domain/entities/active_profile.dart';
import '../../../../discovery/domain/entities/received_like.dart';
import '../../../../discovery/presentation/widgets/member_actions.dart';
import '../../../../spotlight/domain/entities/featured_member.dart';
import '../../../domain/entities/home_spotlight.dart';
import '../../../../stories/rail/presentation/bloc/stories_rail_bloc.dart';
import '../../../../stories/rail/presentation/bloc/stories_rail_event.dart';
import '../../../../stories/rail/presentation/widgets/stories_rail.dart';
import '../../../../stories/rail/presentation/widgets/stories_section_visibility.dart';
import '../bloc/home_bloc.dart';
import '../bloc/home_event.dart';
import '../bloc/home_state.dart';
import '../widgets/boy/boy_home_active_section.dart';
import '../widgets/boy/boy_home_liked_section.dart';
import '../widgets/boy/boy_home_parts.dart' show BoyEyebrow;
import '../widgets/boy/boy_home_random_card.dart';
import '../widgets/boy/boy_home_spotlight_section.dart';
import '../widgets/boy/boy_home_tokens.dart';
import '../widgets/boy/boy_home_welcome.dart';
import '../widgets/home_active_section.dart';
import '../widgets/home_hero.dart';
import '../widgets/home_liked_section.dart';
import '../widgets/home_random_banner.dart';
import '../widgets/home_skeleton_hint.dart';
import '../widgets/home_skeleton_style.dart';
import '../widgets/home_spotlight_section.dart';

/// Home, in the website's order: the welcome and today's activity, the
/// members online now, the random call banner (boys), stories, the featured
/// Spotlight and who liked the member. Each section loads, fails and
/// refreshes on its own. Needs a [HomeBloc] and a `StoriesRailBloc` above
/// it (and the app's `ActiveCallBloc` for calls).
///
/// Until the member's profile arrives the page shows the boy's or the girl's
/// skeleton, picked by [skeletonHint] (the signed-in account's role and first
/// name, read at the route); without a hint it shows the boy's.
class HomePage extends StatelessWidget {
  const HomePage({this.skeletonHint, super.key});

  final HomeSkeletonHint? skeletonHint;

  Future<void> _refresh(BuildContext context) {
    final home = Completer<void>();
    final stories = Completer<void>();
    context.read<HomeBloc>().add(HomeRefreshRequested(done: home));
    context.read<StoriesRailBloc>().add(
      StoriesRailRefreshRequested(done: stories),
    );
    return Future.wait([home.future, stories.future]);
  }

  void _onState(BuildContext context, HomeState state) {
    final text = appText;
    switch (state) {
      case HomeInterestSet(:final profile, :final name, :final interested):
        AppToast.success(
          context,
          profile.isGirl
              ? (interested
                    ? text.discoveryToastInterestSent(name)
                    : text.discoveryToastInterestWithdrawn)
              : (interested
                    ? text.discoveryToastLiked(name)
                    : text.discoveryToastUnliked),
        );
      case HomeActionFailed(:final failure):
        AppToast.error(context, text.failureMessage(failure));
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) => BlocConsumer<HomeBloc, HomeState>(
    listenWhen: (previous, next) =>
        next is HomeInterestSet || next is HomeActionFailed,
    listener: _onState,
    builder: (context, state) => state is HomeLoaded && !state.profile.isGirl
        ? _boyHome(context, state)
        : state is HomeInitial || state is HomeLoading
        ? _skeleton(context)
        : PageScroll(
            onRefresh: () => _refresh(context),
            children: switch (state) {
              HomeInitial() || HomeLoading() => const [],
              HomeFailure(:final failure) => [
                PageFailure(
                  title: appText.homeLoadFailed,
                  failure: failure,
                  onRetry: () => context.read<HomeBloc>().add(
                    const HomeRefreshRequested(),
                  ),
                ),
              ],
              HomeLoaded() => _loaded(context, state),
            },
          ),
  );

  /// The page while the profile loads: the page's own sections, drawn with
  /// placeholder data as bones, in the padding of the loaded layout, so nothing
  /// moves when it is replaced. The skeleton of the member's kind is picked by
  /// the hint.
  Widget _skeleton(BuildContext context) {
    final hint = skeletonHint;
    final girl = hint != null && hint.isGirl;
    final name = hint?.firstName ?? '';
    const loading = _Sections(
      active: HomeSectionLoading<ActiveProfiles>(),
      likes: HomeSectionLoading<ReceivedLikesPage>(),
      unread: HomeSectionLoading<int>(),
      spotlight: HomeSectionLoading<HomeSpotlight>(),
    );
    return PageScroll(
      padding: girl ? const EdgeInsets.fromLTRB(20, 14, 20, 28) : _boyPadding,
      onRefresh: () => _refresh(context),
      children: [
        HomeSkeletonStyle.page(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: girl
                ? _girlChildren(
                    context,
                    name: name,
                    sections: loading,
                    skeleton: true,
                  )
                : _boyChildren(
                    context,
                    name: name,
                    sections: loading,
                    skeleton: true,
                  ),
          ),
        ),
      ],
    );
  }

  static const _boyPadding = EdgeInsets.fromLTRB(16, 8, 16, 24);

  /// The boy's Home: the same sections and handlers as [_loaded], drawn with
  /// the boy-only widgets (compact premium look).
  Widget _boyHome(BuildContext context, HomeLoaded state) => PageScroll(
    padding: _boyPadding,
    onRefresh: () => _refresh(context),
    children: _boyChildren(
      context,
      name: state.profile.name,
      photoUrl: state.profile.photoUrl,
      sections: _Sections(
        active: state.active,
        likes: state.likes,
        unread: state.unread,
        spotlight: state.spotlight,
        pendingLikes: state.pendingLikes,
      ),
    ),
  );

  /// The boy's sections for [sections]; [skeleton] draws the stories rail as
  /// its placeholder (the page's skeleton draws everything as bones).
  List<Widget> _boyChildren(
    BuildContext context, {
    required String name,
    required _Sections sections,
    String? photoUrl,
    bool skeleton = false,
  }) {
    final bloc = context.read<HomeBloc>();
    String? readRole() => 'boy';
    final first = name.trim().split(RegExp(r'\s+')).first;
    const gap = SizedBox(height: BoyHomeTokens.section);
    return [
      BoyHomeWelcome(
        firstName: first,
        readRole: readRole,
        onExplore: () => context.go(AppRoutes.explore),
      ),
      const SizedBox(height: BoyHomeTokens.gapM),
      BoyHomeActivity(
        online: _count(sections.active, (value) => value.online),
        liked: _count(sections.likes, (value) => value.total),
        unread: sections.unread,
        onOnline: () => context.go(AppRoutes.explore),
        onLikes: () => context.go(AppRoutes.likes),
        onChats: () => context.go(AppRoutes.chats),
      ),
      gap,
      BoyHomeActiveSection(
        section: sections.active,
        pendingLikes: sections.pendingLikes,
        onRetry: () => bloc.add(const HomeActiveRetried()),
        onCheckAgain: () => bloc.add(const HomeActiveRefreshRequested()),
        onViewAll: () => context.go(AppRoutes.online),
        onOpenProfile: (person) =>
            context.push(AppRoutes.memberProfileFor(person.id!)),
        onToggleLike: (person) => bloc.add(HomeLikeToggled(person)),
        onVideo: (person) => _call(context, person, CallType.video),
        onAudio: (person) => _call(context, person, CallType.audio),
        onChat: (person) => _openChat(
          context,
          id: person.id!,
          name: person.name,
          photo: person.photoUrl,
        ),
      ),
      const SizedBox(height: BoyHomeTokens.gapM),
      BoyHomeRandomCard(readRole: readRole),
      gap,
      StoriesSectionVisibility(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            BoyEyebrow(appText.homeStoriesEyebrow),
            const SizedBox(height: 6),
            StoriesRail(
              ownName: name,
              ownPhotoUrl: photoUrl,
              look: StoriesRailLook.segmented,
              placeholder: skeleton,
              boneColor: HomeSkeletonStyle.bone,
            ),
            gap,
          ],
        ),
      ),
      BoyHomeSpotlightSection(
        section: sections.spotlight,
        onVideoCall: (member) => _callFeatured(context, member),
        onChat: (member) => _openChat(
          context,
          id: member.id,
          name: member.name,
          photo: member.photoUrl,
        ),
        onOpenSpotlight: () => context.push(AppRoutes.spotlight),
      ),
      if (sections.spotlight is! HomeSectionFailed) gap,
      BoyHomeLikedSection(
        section: sections.likes,
        onRetry: () => bloc.add(const HomeLikesRetried()),
        onViewAll: () => context.go(AppRoutes.likes),
        onOpen: (like) => openMemberProfile(context, like.profile),
      ),
    ];
  }

  List<Widget> _loaded(BuildContext context, HomeLoaded state) => _girlChildren(
    context,
    name: state.profile.name,
    photoUrl: state.profile.photoUrl,
    girl: state.profile.isGirl,
    sections: _Sections(
      active: state.active,
      likes: state.likes,
      unread: state.unread,
      spotlight: state.spotlight,
      pendingLikes: state.pendingLikes,
    ),
    interested: state.featuredInterested,
    interestBusy: state.featuredInterestBusy,
  );

  /// The standard (girl's) sections for [sections].
  List<Widget> _girlChildren(
    BuildContext context, {
    required String name,
    required _Sections sections,
    String? photoUrl,
    bool girl = true,
    bool? interested,
    bool interestBusy = false,
    bool skeleton = false,
  }) {
    final bloc = context.read<HomeBloc>();
    String? readRole() => girl ? 'girl' : 'boy';
    final first = name.trim().split(RegExp(r'\s+')).first;
    return [
      HomeHero(
        firstName: first,
        forGirl: girl,
        online: _count(sections.active, (value) => value.online),
        liked: _count(sections.likes, (value) => value.total),
        unread: sections.unread,
        readRole: readRole,
        // Girls get no Explore: no hero button, and the online count opens
        // the Online now page instead.
        onExplore: girl ? null : () => context.go(AppRoutes.explore),
        onOnline: () => context.go(girl ? AppRoutes.online : AppRoutes.explore),
        onLikes: () => context.go(AppRoutes.likes),
        onChats: () => context.go(AppRoutes.chats),
      ),
      const SizedBox(height: 24),
      HomeActiveSection(
        forGirl: girl,
        section: sections.active,
        pendingLikes: sections.pendingLikes,
        onRetry: () => bloc.add(const HomeActiveRetried()),
        onCheckAgain: () => bloc.add(const HomeActiveRefreshRequested()),
        onViewAll: () => context.go(AppRoutes.online),
        onOpenProfile: (person) =>
            context.push(AppRoutes.memberProfileFor(person.id!)),
        onToggleLike: (person) => bloc.add(HomeLikeToggled(person)),
        onVideo: (person) => _call(context, person, CallType.video),
        onAudio: (person) => _call(context, person, CallType.audio),
        onChat: (person) => _openChat(
          context,
          id: person.id!,
          name: person.name,
          photo: person.photoUrl,
        ),
      ),
      if (!girl) ...[
        const SizedBox(height: 20),
        HomeRandomBanner(readRole: readRole),
      ],
      const SizedBox(height: 24),
      StoriesSectionVisibility(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Eyebrow(appText.homeStoriesEyebrow),
            const SizedBox(height: 6),
            StoriesRail(
              ownName: name,
              ownPhotoUrl: photoUrl,
              placeholder: skeleton,
              boneColor: HomeSkeletonStyle.bone,
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
      HomeSpotlightSection(
        section: sections.spotlight,
        forGirl: girl,
        interested: interested,
        interestBusy: interestBusy,
        onVideoCall: (member) => _callFeatured(context, member),
        onChat: (member) => _openChat(
          context,
          id: member.id,
          name: member.name,
          photo: member.photoUrl,
        ),
        onToggleInterest: () => bloc.add(const HomeFeaturedInterestToggled()),
        onOpenSpotlight: () => context.push(AppRoutes.spotlight),
      ),
      if (sections.spotlight is! HomeSectionFailed) const SizedBox(height: 24),
      HomeLikedSection(
        section: sections.likes,
        onRetry: () => bloc.add(const HomeLikesRetried()),
        onViewAll: () => context.go(AppRoutes.likes),
        onOpen: (like) => openMemberProfile(context, like.profile),
      ),
    ];
  }

  /// A count section that follows [section]: loading, failed or its number.
  static HomeSection<int> _count<T>(
    HomeSection<T> section,
    int Function(T value) number,
  ) => switch (section) {
    HomeSectionLoading<T>() => const HomeSectionLoading<int>(),
    HomeSectionFailed<T>(:final failure) => HomeSectionFailed<int>(failure),
    HomeSectionReady<T>(:final value) => HomeSectionReady<int>(number(value)),
  };

  /// Places a call to [person]: the server prices and charges it; the rate
  /// only words the confirmation (free unless the member is a paid host).
  void _call(BuildContext context, ActiveProfile person, CallType type) {
    final rate = !person.isPaidHost
        ? null
        : type == CallType.video
        ? person.videoRate
        : person.audioRate;
    startCall(
      context,
      StartCallRequest(
        type: type,
        target: CallTarget.profile(person.profileKey),
        peerName: person.name,
        peerPhoto: person.photoUrl,
        peerAge: person.age,
        rate: rate != null && rate > 0 ? rate : null,
        free: rate == null || rate == 0,
      ),
    );
  }

  void _callFeatured(BuildContext context, FeaturedMember member) => startCall(
    context,
    StartCallRequest.callee(
      member.id,
      type: CallType.video,
      peerName: member.name,
      peerPhoto: member.photoUrl,
      peerAge: member.age,
    ),
  );

  /// Opens the conversation with a member: the chat module finds or creates
  /// the thread.
  void _openChat(
    BuildContext context, {
    required int id,
    required String name,
    required String? photo,
  }) {
    context.push(
      AppRoutes.threadFor('new'),
      extra: <String, Object?>{
        'participantId': id,
        'name': name,
        'photo': photo,
      },
    );
  }
}

/// The page's data sections, as one value for the boy's and the girl's Home.
class _Sections {
  const _Sections({
    required this.active,
    required this.likes,
    required this.unread,
    required this.spotlight,
    this.pendingLikes = const {},
  });

  final HomeSection<ActiveProfiles> active;
  final HomeSection<ReceivedLikesPage> likes;
  final HomeSection<int> unread;
  final HomeSection<HomeSpotlight> spotlight;
  final Set<String> pendingLikes;
}
