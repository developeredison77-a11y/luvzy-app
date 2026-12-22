import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/entrance_animation.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../../../shared/widgets/page_sliver_scroll.dart';
import '../../../../../shared/widgets/pagination/load_more_trigger.dart';
import '../../../../../shared/widgets/pagination/pagination_footer.dart';
import '../../../domain/entities/referral_summary.dart';
import '../bloc/referrals_bloc.dart';
import '../bloc/referrals_event.dart';
import '../bloc/referrals_state.dart';
import '../widgets/referral_code_card.dart';
import '../widgets/referral_how_it_works.dart';
import '../widgets/referral_progress_list.dart';
import '../widgets/referral_rewards_list.dart';
import '../widgets/referrals_placeholders.dart';

/// Invite friends (boys only): the member's code, link and QR, how the
/// program works, and how far each invited friend is toward the reward.
class ReferralsPage extends StatefulWidget {
  const ReferralsPage({super.key});

  @override
  State<ReferralsPage> createState() => _ReferralsPageState();
}

class _ReferralsPageState extends State<ReferralsPage> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: l10n.commonActionBack,
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.home),
        ),
        title: Text(l10n.referralsTitle),
      ),
      body: SafeArea(
        top: false,
        child: BlocBuilder<ReferralsBloc, ReferralsState>(
          builder: (context, state) {
            final bloc = context.read<ReferralsBloc>();
            final loaded = state is ReferralsLoaded ? state : null;
            return LoadMoreTrigger(
              controller: _scroll,
              enabled: loaded?.canLoadMore ?? false,
              itemCount: loaded?.items.length ?? 0,
              onLoadMore: () => bloc.add(const ReferralsMoreRequested()),
              child: PageSliverScroll(
                controller: _scroll,
                onRefresh: () {
                  final done = Completer<void>();
                  bloc.add(ReferralsRefreshRequested(done: done));
                  return done.future;
                },
                header: [
                  PageHeading(
                    eyebrow: l10n.referralsEyebrow,
                    title: l10n.referralsTitle,
                    subtitle: l10n.referralsSubtitle,
                  ),
                  ..._header(context, state),
                ],
                body: (context, width) =>
                    loaded == null ? const [] : _list(context, loaded),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _friendsHeading(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Semantics(
      header: true,
      child: Text(
        appText.referralsFriendsHeading,
        style: Styles.quicksand17Bold.copyWith(
          color: AppColors.of(context).textPrimary,
        ),
      ),
    ),
  );

  Widget _row(ReferredFriend friend, int thresholdMinor, {Key? key}) => Padding(
    key: key,
    padding: const EdgeInsets.only(bottom: 8),
    child: ReferralProgressTile(friend: friend, thresholdMinor: thresholdMinor),
  );

  /// [count] real rows of placeholder friends, painted as bones.
  Widget _rows(int count) => PageSkeleton(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < count; i++)
          _row(ReferralsPlaceholders.friend(i), 50000),
      ],
    ),
  );

  List<Widget> _header(BuildContext context, ReferralsState state) {
    final l10n = appText;
    switch (state) {
      case ReferralsInitial() || ReferralsLoading():
        return [
          PageSkeleton(
            child: ReferralCodeCard(summary: ReferralsPlaceholders.summary),
          ),
          const SizedBox(height: 14),
          const PageSkeleton(
            child: ReferralHowItWorks(thresholdMinor: 50000, rewardCoins: 500),
          ),
          const SizedBox(height: 20),
          _friendsHeading(context),
          _rows(3),
        ];
      case final ReferralsFailure failed:
        if (failed.notBoy) {
          return [
            StateNote(
              icon: Icons.info_outline,
              title: l10n.referralsBoysOnlyTitle,
              message: l10n.referralsBoysOnlyMessage,
            ),
          ];
        }
        return [
          PageFailure(
            title: l10n.referralsUnavailableTitle,
            failure: failed.failure,
            onRetry: () =>
                context.read<ReferralsBloc>().add(const ReferralsRetried()),
          ),
        ];
      case final ReferralsLoaded loaded:
        return [
          ReferralCodeCard(summary: loaded.summary),
          const SizedBox(height: 14),
          ReferralHowItWorks(
            thresholdMinor: loaded.summary.thresholdMinor,
            rewardCoins: loaded.summary.rewardCoins,
          ),
          const SizedBox(height: 20),
          _friendsHeading(context),
        ];
    }
  }

  List<Widget> _list(BuildContext context, ReferralsLoaded state) {
    final l10n = appText;
    final bloc = context.read<ReferralsBloc>();
    final threshold = state.summary.thresholdMinor;
    if (state.items.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: EmptyState(
            icon: Icons.group_add_outlined,
            title: l10n.referralsEmptyTitle,
            message: l10n.referralsEmptyMessage,
          ),
        ),
      ];
    }
    return [
      SliverList.builder(
        itemCount: state.items.length,
        itemBuilder: (context, i) {
          final friend = state.items[i];
          return EntranceAnimation(
            id: friend.id,
            index: i,
            child: _row(
              friend,
              threshold,
              key: ValueKey('referral-${friend.id}'),
            ),
          );
        },
      ),
      SliverPaginationFooter(
        hasMore: state.hasMore,
        loading: state.loadingMore,
        failure: state.moreFailure,
        onRetry: () => bloc.add(const ReferralsMoreRetried()),
        skeleton: _rows(2),
      ),
      // The rewards come after the last page so the list above can still
      // load more near its end.
      if (!state.hasMore && state.summary.rewards.isNotEmpty)
        SliverToBoxAdapter(
          child: ReferralRewardsList(rewards: state.summary.rewards),
        ),
    ];
  }
}
