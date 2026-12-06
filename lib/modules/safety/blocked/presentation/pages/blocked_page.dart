import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/busy_spinner.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../bloc/blocked_bloc.dart';
import '../bloc/blocked_event.dart';
import '../bloc/blocked_state.dart';
import '../widgets/blocked_member_tile.dart';

/// Members the signed-in member blocked (on LUVZY or for messages only),
/// with Unblock. Website: Safety center "Blocked profiles".
class BlockedPage extends StatelessWidget {
  const BlockedPage({super.key});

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
          builder: (context, state) => PageScroll(
            onRefresh: () {
              final done = Completer<void>();
              context.read<BlockedBloc>().add(
                BlockedRefreshRequested(done: done),
              );
              return done.future;
            },
            children: [
              PageHeading(
                eyebrow: l10n.safetyCenterEyebrow,
                title: l10n.safetyBlockedTitle,
                subtitle: l10n.safetyBlockedSubtitle,
              ),
              ..._body(context, state),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context, BlockedState state) {
    final l10n = appText;
    final bloc = context.read<BlockedBloc>();
    switch (state) {
      case BlockedInitial() || BlockedLoading():
        return const [SkeletonTileList(count: 6)];
      case BlockedFailure(:final failure):
        return [
          ErrorNote(
            title: l10n.safetyBlockedUnavailable,
            message: l10n.failureMessage(failure),
            onRetry: () => bloc.add(const BlockedRetried()),
          ),
        ];
      case BlockedLoaded():
        if (state.isEmpty && !state.hasMore) {
          return [
            EmptyState(
              icon: Icons.shield_outlined,
              title: l10n.safetyBlockedEmptyTitle,
              message: l10n.safetyBlockedEmptyMessage,
            ),
          ];
        }
        final loadMoreFailure = state.loadMoreFailure;
        return [
          for (final member in state.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: BlockedMemberTile(
                key: ValueKey(member.key),
                member: member,
                unblocking: state.unblocking.contains(member.key),
                onUnblock: () => bloc.add(BlockedUnblockRequested(member)),
              ),
            ),
          if (loadMoreFailure != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  l10n.failureMessage(loadMoreFailure),
                  style: Styles.quicksand12.copyWith(color: Palette.danger),
                ),
              ),
            ),
          if (state.loadingMore)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Semantics(
                  label: l10n.commonLoading,
                  child: const BusySpinner(color: Palette.violet),
                ),
              ),
            )
          else if (state.hasMore)
            AppOutlineButton(
              label: l10n.commonLoadMore,
              icon: Icons.expand_more_rounded,
              onPressed: () => bloc.add(const BlockedLoadMoreRequested()),
            ),
          const SizedBox(height: 8),
          Text(
            l10n.safetyBlockedFooter,
            style: Styles.quicksand12.copyWith(
              color: AppColors.of(context).textDim,
            ),
          ),
        ];
    }
  }
}
