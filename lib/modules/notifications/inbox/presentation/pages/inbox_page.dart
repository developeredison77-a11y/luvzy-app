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
import '../../../../../shared/widgets/busy_spinner.dart';
import '../../../domain/entities/app_notification.dart';
import '../bloc/inbox_bloc.dart';
import '../bloc/inbox_event.dart';
import '../bloc/inbox_state.dart';
import '../widgets/notification_tile.dart';

/// The in-app notification inbox with category tabs, paging, mark read and
/// mark all read. Website: Notifications page (`notificationsPage`).
class InboxPage extends StatelessWidget {
  const InboxPage({super.key});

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
        title: Text(l10n.commonNavNotifications),
      ),
      body: SafeArea(
        top: false,
        child: BlocConsumer<InboxBloc, InboxState>(
          listenWhen: (previous, current) =>
              current is InboxAllMarkedRead || current is InboxActionFailed,
          listener: (context, state) {
            switch (state) {
              case InboxAllMarkedRead():
                AppToast.success(context, appText.notificationsToastAllRead);
              case InboxActionFailed(:final failure):
                AppToast.error(context, appText.failureMessage(failure));
              default:
                break;
            }
          },
          builder: (context, state) {
            final bloc = context.read<InboxBloc>();
            final loaded = state is InboxLoaded ? state : null;
            final canMarkAll =
                loaded != null &&
                !loaded.actionInProgress &&
                loaded.unreadCount > 0;
            return PageScroll(
              onRefresh: () {
                final done = Completer<void>();
                bloc.add(InboxRefreshRequested(done: done));
                return done.future;
              },
              children: [
                PageHeading(
                  eyebrow: l10n.notificationsScreenEyebrow,
                  title: l10n.commonNavNotifications,
                  subtitle: l10n.notificationsScreenSubtitle,
                ),
                _CategoryTabs(
                  selected: state.category,
                  onSelected: (category) =>
                      bloc.add(InboxCategorySelected(category)),
                ),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    icon: const Icon(Icons.done_all_rounded, size: 18),
                    onPressed: canMarkAll
                        ? () => bloc.add(const InboxMarkAllReadRequested())
                        : null,
                    label: Text(l10n.notificationsScreenMarkAllRead),
                  ),
                ),
                const SizedBox(height: 6),
                ..._body(context, state),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context, InboxState state) {
    final l10n = appText;
    final bloc = context.read<InboxBloc>();
    switch (state) {
      case InboxInitial() || InboxLoading():
        return const [SkeletonTileList(count: 6, avatar: 44)];
      case InboxFailure(:final failure):
        return [
          ErrorNote(
            title: l10n.notificationsInboxUnavailableTitle,
            message: l10n.failureMessage(failure),
            onRetry: () => bloc.add(const InboxRetried()),
          ),
        ];
      case InboxLoaded():
        final first = state.pages.firstOrNull;
        return [
          if (first is InboxPageFailed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ErrorNote(
                title: l10n.notificationsInboxUnavailableTitle,
                message: l10n.failureMessage(first.failure),
                onRetry: () => bloc.add(const InboxPageRetried(1)),
              ),
            ),
          if (state.isEmpty)
            EmptyState(
              icon: Icons.notifications_none_rounded,
              title: l10n.notificationsInboxEmptyTitle,
              message: l10n.notificationsInboxEmptyMessage,
            ),
          for (final item in state.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: NotificationTile(
                key: ValueKey(item.id),
                notification: item,
                onTap: () => bloc.add(InboxNotificationOpened(item)),
              ),
            ),
          for (var index = 1; index < state.pages.length; index++)
            if (state.pages[index] is InboxPageFailed)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppOutlineButton(
                  label: index == state.pages.length - 1
                      ? l10n.notificationsRetryLoadingMore
                      : l10n.notificationsRetryPage(index + 1),
                  icon: Icons.refresh_rounded,
                  onPressed: () => bloc.add(InboxPageRetried(index + 1)),
                ),
              ),
          if (state.isLoadingPage)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Semantics(
                  label: l10n.commonLoading,
                  child: const BusySpinner(color: Palette.violet),
                ),
              ),
            )
          else if (state.canLoadMore)
            AppOutlineButton(
              label: l10n.commonLoadMore,
              icon: Icons.expand_more_rounded,
              onPressed: () => bloc.add(const InboxLoadMoreRequested()),
            ),
          const SizedBox(height: 10),
        ];
    }
  }
}

class _CategoryTabs extends StatelessWidget {
  const _CategoryTabs({required this.selected, required this.onSelected});

  final NotificationCategory selected;
  final ValueChanged<NotificationCategory> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final category in NotificationCategory.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                materialTapTargetSize: MaterialTapTargetSize.padded,
                label: Text(switch (category) {
                  NotificationCategory.all => l10n.notificationsCategoryAll,
                  NotificationCategory.matches =>
                    l10n.notificationsCategoryMatches,
                  NotificationCategory.chats => l10n.notificationsCategoryChats,
                  NotificationCategory.calls => l10n.notificationsCategoryCalls,
                  NotificationCategory.system =>
                    l10n.notificationsCategorySystem,
                }),
                selected: selected == category,
                onSelected: (_) => onSelected(category),
              ),
            ),
        ],
      ),
    );
  }
}
