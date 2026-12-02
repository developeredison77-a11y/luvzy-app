import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../../../../calls/domain/entities/call_record.dart';
import '../../../../calls/domain/entities/call_target.dart';
import '../../../../calls/live_call/presentation/start_call.dart';
import '../../../../discovery/domain/entities/active_profile.dart';
import '../../../../discovery/domain/entities/profile_incomplete.dart';
import '../../../../stories/rail/presentation/bloc/stories_rail_bloc.dart';
import '../../../../stories/rail/presentation/bloc/stories_rail_event.dart';
import '../../../../stories/rail/presentation/widgets/stories_rail.dart';
import '../bloc/home_bloc.dart';
import '../bloc/home_event.dart';
import '../bloc/home_state.dart';
import '../widgets/active_member_tile.dart';
import '../widgets/home_cards.dart';
import '../widgets/home_heading.dart';
import '../widgets/section_intro.dart';

/// Home: the members online now, random calls (boys), stories, the member's
/// profile, presence (girls) or coin balance (boys) and shortcuts. Needs a
/// [HomeBloc] and a `StoriesRailBloc` above it.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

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
      case HomeInterestSet(:final name, :final interested):
        AppToast.info(
          context,
          interested
              ? text.discoveryToastInterestSent(name)
              : text.discoveryToastInterestWithdrawn,
        );
      case HomePresenceSet(:final online):
        AppToast.info(
          context,
          online ? text.homeToastOnline : text.homeToastOffline,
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
        next is HomeInterestSet ||
        next is HomePresenceSet ||
        next is HomeActionFailed,
    listener: _onState,
    builder: (context, state) => PageScroll(
      onRefresh: () => _refresh(context),
      children: switch (state) {
        HomeInitial() || HomeLoading() => const [SkeletonList(count: 3)],
        HomeFailure(:final failure) => [
          ErrorNote(
            title: appText.homeActiveUnavailableTitle,
            message: appText.failureMessage(failure),
            onRetry: () =>
                context.read<HomeBloc>().add(const HomeRefreshRequested()),
          ),
        ],
        HomeLoaded() => _loaded(context, state),
      },
    ),
  );

  List<Widget> _loaded(BuildContext context, HomeLoaded state) {
    final text = appText;
    final profile = state.profile;
    final girl = profile.isGirl;
    final active = state.active;
    return [
      HomeHeading(isGirl: girl),
      const SizedBox(height: 22),
      SectionIntro(
        title: girl ? text.homeActiveTitleGirl : text.homeActiveTitleBoy,
        subtitle: girl
            ? text.homeActiveSubtitleGirl
            : text.homeActiveSubtitleBoy,
        action: active == null
            ? null
            : text.homeActiveOnlineCount(active.online),
      ),
      const SizedBox(height: 10),
      ..._activeSection(context, state),
      if (!girl) ...[
        const SizedBox(height: 15),
        RandomCallCard(onTap: () => context.go(AppRoutes.calls)),
      ],
      const SizedBox(height: 24),
      StoriesRail(ownName: profile.name, ownPhotoUrl: profile.photoUrl),
      const SizedBox(height: 20),
      HomeProfileCard(
        name: profile.name,
        age: profile.age,
        city: profile.city,
        isGirl: girl,
        photoUrl: profile.photoUrl,
        onTap: () => context.push(AppRoutes.editProfile),
      ),
      const SizedBox(height: 12),
      HomeNoteCard(title: text.homePostsTitle, message: text.homePostsMessage),
      const SizedBox(height: 12),
      if (girl)
        PresenceCard(
          online: state.online,
          busy: state.presenceBusy,
          onToggle: (online) =>
              context.read<HomeBloc>().add(HomePresenceToggled(online)),
        )
      else
        WalletCard(
          balance: state.balance,
          onTap: () => context.push(AppRoutes.wallet),
        ),
      const SizedBox(height: 12),
      const GoalCard(),
      const SizedBox(height: 12),
      const LevelCard(),
      const SizedBox(height: 12),
      QuickLinksCard(
        links: [
          QuickLink(
            label: text.commonNavDiscover,
            icon: Icons.explore_outlined,
            onTap: () => context.go(AppRoutes.discover),
          ),
          QuickLink(
            label: text.commonNavMatches,
            icon: Icons.favorite_border,
            onTap: () => context.go(AppRoutes.matches),
          ),
          QuickLink(
            label: text.chatScreenTitle,
            icon: Icons.chat_bubble_outline,
            onTap: () => context.go(AppRoutes.chats),
          ),
          if (!girl)
            QuickLink(
              label: text.homeQuickBuyCoins,
              icon: Icons.monetization_on_outlined,
              onTap: () => context.push(AppRoutes.wallet),
            ),
        ],
      ),
      const SizedBox(height: 15),
      StateNote(
        icon: Icons.info_outline,
        title: text.homeActivityTitle,
        message: text.homeActivityMessage,
      ),
    ];
  }

  List<Widget> _activeSection(BuildContext context, HomeLoaded state) {
    final text = appText;
    final active = state.active;
    final failure = state.activeFailure;
    if (active == null && failure == null) {
      return const [LoadingSkeleton(height: 173, radius: 22)];
    }
    if (active == null) {
      return [
        StateNote(
          icon: Icons.lock_outline,
          title: text.homeActiveUnavailableTitle,
          message: _activeFailureMessage(failure!),
        ),
        const SizedBox(height: 8),
        AppOutlineButton(
          label: text.commonActionRetry,
          icon: Icons.refresh_rounded,
          onPressed: () =>
              context.read<HomeBloc>().add(const HomeActiveRetried()),
        ),
      ];
    }
    if (active.profiles.isEmpty) {
      return [
        EmptyState(
          icon: Icons.people_outline,
          title: text.homeActiveEmptyTitle,
          message: text.homeActiveEmptyMessage,
        ),
      ];
    }
    final girl = state.profile.isGirl;
    return [
      SizedBox(
        height: 173,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: active.profiles.length,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (context, index) {
            final person = active.profiles[index];
            final id = person.id;
            return ActiveMemberTile(
              profile: person,
              forGirl: girl,
              interestPending: state.pendingInterest.contains(
                person.profileKey,
              ),
              onOpenProfile: id == null
                  ? null
                  : () => context.push(AppRoutes.memberProfileFor(id)),
              onInterest: () =>
                  context.read<HomeBloc>().add(HomeInterestToggled(person)),
              onConnect: () => _connect(context, person, state.balance),
            );
          },
        ),
      ),
    ];
  }

  /// A 403 means the member's own profile is incomplete; otherwise the
  /// server's message, or the generic one.
  String _activeFailureMessage(Failure failure) {
    final text = appText;
    if (failure.profileIncomplete) return text.homeActiveProfileIncomplete;
    final server = failure.serverMessage?.trim();
    return server == null || server.isEmpty ? text.homeActiveLoadError : server;
  }

  /// Places a call to [person]: video when she takes video calls, otherwise
  /// audio. The server prices and charges it; the rate and the balance only
  /// word the confirmation.
  void _connect(BuildContext context, ActiveProfile person, int? balance) {
    final video = person.videoEnabled;
    final rate = video ? person.videoRate : person.audioRate;
    startCall(
      context,
      StartCallRequest(
        type: video ? CallType.video : CallType.audio,
        target: CallTarget.profile(person.profileKey),
        peerName: person.name,
        peerPhoto: person.photoUrl,
        peerAge: person.age,
        rate: rate,
        free: rate == null,
        balance: balance,
      ),
    );
  }
}
