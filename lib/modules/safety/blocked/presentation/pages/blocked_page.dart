import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/entrance_animation.dart';
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/page_sliver_scroll.dart';
import '../../../../../shared/widgets/pagination/load_more_trigger.dart';
import '../../../../../shared/widgets/pagination/pagination_footer.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../bloc/blocked_bloc.dart';
import '../bloc/blocked_event.dart';
import '../bloc/blocked_state.dart';
import '../../../domain/entities/blocked_member.dart';
import '../widgets/blocked_member_tile.dart';
import '../widgets/blocked_placeholders.dart';

/// Members the signed-in member blocked (on LUVZY or for messages only),
/// with Unblock. Website: Safety center "Blocked profiles".
class BlockedPage extends StatefulWidget {
  const BlockedPage({super.key});

  @override
  State<BlockedPage> createState() => _BlockedPageState();
}

class _BlockedPageState extends State<BlockedPage> {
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
              context.canPop() ? context.pop() : context.go(AppRoutes.safety),
        ),
        title: Text(l10n.safetyBlockedTitle),
      ),
      body: SafeArea(
        top: false,
        child: BlocConsumer<BlockedBloc, BlockedState>(
          listenWhen: (previous, current) =>
              current is BlockedMemberUnblocked ||
              current is BlockedUnblockFailed,
          listener: (context, state) {
            final l10n = appText;
            switch (state) {
              case BlockedMemberUnblocked(:final member):
                AppToast.success(
                  context,
                  l10n.safetyBlockedUnblocked(member.name),
                );
              case BlockedUnblockFailed(:final failure):
                AppToast.error(context, l10n.failureMessage(failure));
              default:
                break;
            }
          },
          builder: (context, state) {
            final loaded = state is BlockedLoaded ? state : null;
            return LoadMoreTrigger(
              controller: _scroll,
              enabled:
                  loaded != null &&
                  loaded.hasMore &&
                  !loaded.loadingMore &&
                  loaded.loadMoreFailure == null,
              itemCount: loaded?.items.length ?? 0,
              onLoadMore: () => context.read<BlockedBloc>().add(
                const BlockedLoadMoreRequested(),
              ),
              child: PageSliverScroll(
                controller: _scroll,
                onRefresh: () {
                  final done = Completer<void>();
                  context.read<BlockedBloc>().add(
                    BlockedRefreshRequested(done: done),
                  );
                  return done.future;
                },
                header: [
                  PageHeading(
                    eyebrow: l10n.safetyCenterEyebrow,
                    title: l10n.safetyBlockedTitle,
                    subtitle: l10n.safetyBlockedSubtitle,
                  ),
                ],
                body: (context, contentWidth) => _body(context, state),
              ),
            );
          },
        ),
      ),
    );
  }

  /// One blocked member row: what the loaded list and the skeleton draw.
  Widget _row(
    BlockedMember member, {
    Key? key,
    bool unblocking = false,
    VoidCallback? onUnblock,
  }) => Padding(
    key: key,
    padding: const EdgeInsets.only(bottom: 10),
    child: BlockedMemberTile(
      member: member,
      unblocking: unblocking,
      onUnblock: onUnblock ?? () {},
    ),
  );

  /// [count] real rows of placeholder members, painted as bones.
  /// The first load also draws the footer note, which sits under the rows.
  Widget _skeleton(BuildContext context, int count, {bool footer = false}) =>
      PageSkeleton(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < count; i++) _row(BlockedPlaceholders.member(i)),
            if (footer) _footer(context),
          ],
        ),
      );

  /// The note under the list (what Unblocking does).
  Widget _footer(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 8),
      Text(
        appText.safetyBlockedFooter,
        style: Styles.quicksand12.copyWith(
          color: AppColors.of(context).textDim,
        ),
      ),
    ],
  );

  List<Widget> _body(BuildContext context, BlockedState state) {
    final l10n = appText;
    final bloc = context.read<BlockedBloc>();
    switch (state) {
      case BlockedInitial() || BlockedLoading():
        return [SliverToBoxAdapter(child: _skeleton(context, 7, footer: true))];
      case BlockedFailure(:final failure):
        return [
          SliverToBoxAdapter(
            child: PageFailure(
              title: l10n.safetyBlockedUnavailable,
              failure: failure,
              onRetry: () => bloc.add(const BlockedRetried()),
            ),
          ),
        ];
      case BlockedLoaded():
        if (state.isEmpty && !state.hasMore) {
          return [
            SliverToBoxAdapter(
              child: EmptyState(
                icon: Icons.shield_outlined,
                title: l10n.safetyBlockedEmptyTitle,
                message: l10n.safetyBlockedEmptyMessage,
              ),
            ),
          ];
        }
        return [
          SliverList.builder(
            itemCount: state.items.length,
            itemBuilder: (context, i) {
              final member = state.items[i];
              return EntranceAnimation(
                id: member.key,
                index: i,
                child: _row(
                  member,
                  key: ValueKey(member.key),
                  unblocking: state.unblocking.contains(member.key),
                  onUnblock: () => bloc.add(BlockedUnblockRequested(member)),
                ),
              );
            },
          ),
          SliverPaginationFooter(
            hasMore: state.hasMore,
            loading: state.loadingMore,
            failure: state.loadMoreFailure,
            onRetry: () => bloc.add(const BlockedLoadMoreRetried()),
            skeleton: _skeleton(context, 2),
          ),
          SliverToBoxAdapter(child: _footer(context)),
        ];
    }
  }
}
