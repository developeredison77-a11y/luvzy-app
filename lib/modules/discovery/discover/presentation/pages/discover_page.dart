import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../../../../calls/domain/entities/call_record.dart';
import '../../../domain/entities/member_profile.dart';
import '../../../domain/entities/profile_incomplete.dart';
import '../../../presentation/widgets/complete_profile_note.dart';
import '../../../presentation/widgets/discovery_skeletons.dart';
import '../../../presentation/widgets/member_actions.dart';
import '../bloc/discover_bloc.dart';
import '../bloc/discover_event.dart';
import '../bloc/discover_state.dart';
import '../widgets/circle_action.dart';
import '../widgets/discover_card.dart';

/// Discover: a deck of members to swipe through. Boys pass, like or call;
/// girls send interest.
class DiscoverPage extends StatefulWidget {
  const DiscoverPage({super.key});

  @override
  State<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends State<DiscoverPage> {
  final _pages = PageController();
  int _current = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  DiscoverBloc get _bloc => context.read<DiscoverBloc>();

  Future<void> _refresh() {
    final done = Completer<void>();
    _bloc.add(DiscoverRefreshRequested(done: done));
    return done.future;
  }

  void _call(MemberProfile member) {
    if (member.canVideo) {
      callMember(context, member, CallType.video);
    } else if (member.canAudio) {
      callMember(context, member, CallType.audio);
    } else {
      AppToast.info(context, appText.discoveryToastNotTakingCalls(member.name));
    }
  }

  void _onState(BuildContext context, DiscoverState state) {
    final l10n = appText;
    switch (state) {
      case DiscoverNotice(:final kind, :final memberName):
        final text = switch (kind) {
          DiscoverNoticeKind.skipped => l10n.discoveryToastSkipped(memberName),
          DiscoverNoticeKind.liked => l10n.discoveryToastSavedToLikes(
            memberName,
          ),
          DiscoverNoticeKind.alreadyLiked => l10n.discoveryToastAlreadyLiked(
            memberName,
          ),
          DiscoverNoticeKind.interestSent => l10n.discoveryToastInterestSent(
            memberName,
          ),
          DiscoverNoticeKind.interestWithdrawn =>
            l10n.discoveryToastInterestWithdrawn,
        };
        AppToast.show(context, text);
      case DiscoverActionFailed(:final failure):
        AppToast.error(context, l10n.failureMessage(failure));
      default:
        break;
    }
  }

  Widget _heading(BuildContext context, {bool done = false}) {
    final l10n = appText;
    return PageHeading(
      eyebrow: done
          ? l10n.discoveryDiscoverDoneEyebrow
          : l10n.discoveryDiscoverEyebrow,
      title: done
          ? l10n.discoveryDiscoverDoneTitle
          : l10n.discoveryDiscoverTitle,
      subtitle: done
          ? l10n.discoveryDiscoverDoneSubtitle
          : l10n.discoveryDiscoverSubtitle,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return BlocConsumer<DiscoverBloc, DiscoverState>(
      listenWhen: (previous, current) =>
          current is DiscoverNotice || current is DiscoverActionFailed,
      listener: _onState,
      builder: (context, state) => PageScroll(
        onRefresh: _refresh,
        children: switch (state) {
          DiscoverInitial() || DiscoverLoading() => [
            _heading(context),
            const DiscoverDeckSkeleton(),
          ],
          DiscoverFailure(:final failure) when failure.profileIncomplete => [
            _heading(context),
            const CompleteProfileNote(),
          ],
          DiscoverFailure(:final failure) => [
            _heading(context),
            ErrorNote(
              title: l10n.discoveryDiscoverProfilesUnavailable,
              message: l10n.failureMessage(failure),
              onRetry: () => _bloc.add(const DiscoverRetried()),
            ),
          ],
          DiscoverLoaded(:final deck) when deck.isEmpty => [
            _heading(context, done: true),
            if (state.hasMore || state.loadingMore)
              const SkeletonList(count: 1, itemHeight: 120, radius: 24)
            else ...[
              EmptyState(
                icon: Icons.check_circle_outline,
                title: l10n.discoveryDiscoverCaughtUpTitle,
                message: l10n.discoveryDiscoverCaughtUpMessage,
              ),
              AppOutlineButton(
                label: l10n.discoveryDiscoverExploreProfiles,
                onPressed: () => context.go(AppRoutes.explore),
              ),
            ],
          ],
          DiscoverLoaded() => _deck(context, state),
        },
      ),
    );
  }

  List<Widget> _deck(BuildContext context, DiscoverLoaded state) {
    final l10n = appText;
    final deck = state.deck;
    if (_current >= deck.length) _current = deck.length - 1;
    final member = deck[_current];
    final busy = state.pending.contains(member.id);
    final interested = state.interested.contains(member.id);
    return [
      _heading(context),
      SizedBox(
        height: MediaQuery.sizeOf(context).height * .53,
        child: PageView.builder(
          controller: _pages,
          itemCount: deck.length,
          onPageChanged: (value) {
            setState(() => _current = value);
            if (value >= deck.length - 2) {
              _bloc.add(const DiscoverLoadMoreRequested());
            }
          },
          itemBuilder: (context, index) => DiscoverCard(
            key: ValueKey('deck-${deck[index].id}'),
            member: deck[index],
            onOpen: () => openMemberProfile(
              context,
              deck[index],
              onBlocked: () => _bloc.add(DiscoverMemberRemoved(deck[index].id)),
            ),
          ),
        ),
      ),
      const SizedBox(height: 13),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 26,
        runSpacing: 10,
        children: [
          if (state.viewerIsGirl)
            CircleAction(
              icon: interested ? Icons.close : Icons.favorite_border,
              label: interested
                  ? l10n.discoveryActionUndo
                  : l10n.discoveryActionInterest,
              color: Palette.pink,
              onTap: busy
                  ? null
                  : () => _bloc.add(DiscoverInterestToggled(member)),
            )
          else ...[
            CircleAction(
              icon: Icons.close,
              label: l10n.discoveryActionPass,
              color: Palette.muted,
              onTap: () => _bloc.add(DiscoverPassed(member)),
            ),
            CircleAction(
              icon: Icons.favorite,
              label: l10n.discoveryActionLike,
              color: Palette.pink,
              onTap: busy ? null : () => _bloc.add(DiscoverLiked(member)),
            ),
            CircleAction(
              icon: Icons.videocam_outlined,
              label: l10n.discoveryActionCall,
              color: Palette.violet,
              onTap: () => _call(member),
            ),
          ],
        ],
      ),
      const SizedBox(height: 18),
      AppOutlineButton(
        label: l10n.discoveryDiscoverExploreAll,
        icon: Icons.tune,
        onPressed: () => context.go(AppRoutes.explore),
      ),
      const SizedBox(height: 12),
      StateNote(
        icon: Icons.shield_outlined,
        title: l10n.discoveryDiscoverSafetyTitle,
        message: l10n.discoveryDiscoverSafetyMessage,
      ),
    ];
  }
}
