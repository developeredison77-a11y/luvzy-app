import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/push/notification_links.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/entrance_animation.dart';
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/luvzy_tabs.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/page_sliver_scroll.dart';
import '../../../../../shared/widgets/pagination/load_more_trigger.dart';
import '../../../../../shared/widgets/pagination/pagination_footer.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../domain/entities/app_notification.dart';
import '../bloc/inbox_bloc.dart';
import '../bloc/inbox_event.dart';
import '../bloc/inbox_state.dart';
import '../widgets/inbox_placeholders.dart';
import '../widgets/notification_tile.dart';

/// The in-app notification inbox with category tabs, paging, mark read and
/// mark all read. Website: Notifications page (`notificationsPage`).
class InboxPage extends StatefulWidget {
  const InboxPage({super.key});

  @override
  State<InboxPage> createState() => _InboxPageState();
}

class _InboxPageState extends State<InboxPage> {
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
        title: Text(l10n.commonNavNotifications),
      ),
      body: SafeArea(
        top: false,
        child: BlocConsumer<InboxBloc, InboxState>(
          listenWhen: (previous, current) =>
              current is InboxAllMarkedRead ||
              current is InboxActionFailed ||
              current is InboxNavigationRequested,
          listener: (context, state) {
            switch (state) {
              case InboxAllMarkedRead():
                AppToast.success(context, appText.notificationsToastAllRead);
              case InboxActionFailed(:final failure):
                AppToast.error(context, appText.failureMessage(failure));
              case InboxNavigationRequested(:final destination):
                _open(context, destination);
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
            return LoadMoreTrigger(
              controller: _scroll,
              enabled:
                  loaded != null &&
                  loaded.hasMore &&
                  !loaded.loadingMore &&
                  loaded.loadMoreFailure == null,
              itemCount: loaded?.items.length ?? 0,
              onLoadMore: () => bloc.add(const InboxLoadMoreRequested()),
              child: PageSliverScroll(
                controller: _scroll,
                onRefresh: () {
                  final done = Completer<void>();
                  bloc.add(InboxRefreshRequested(done: done));
                  return done.future;
                },
                header: [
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
                ],
                body: (context, contentWidth) => _body(context, state),
              ),
            );
          },
        ),
      ),
    );
  }

  /// A fixed page replaces the inbox route; a chat or profile goes on top
  /// of it so Back returns here. The inbox link itself stays put.
  void _open(BuildContext context, NotificationDestination destination) {
    if (destination.path == AppRoutes.notifications) return;
    if (destination.parent != null) {
      unawaited(context.push(destination.path));
    } else {
      context.go(destination.path);
    }
  }

  /// One notification row: what the loaded list and the skeleton both draw.
  Widget _row(AppNotification item, {Key? key, VoidCallback? onTap}) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: NotificationTile(
      key: key,
      notification: item,
      onTap: onTap ?? () {},
    ),
  );

  /// [count] real rows of placeholder notifications, painted as bones.
  Widget _skeleton(int count) => PageSkeleton(
    child: Column(
      children: [
        for (var i = 0; i < count; i++) _row(InboxPlaceholders.notification(i)),
      ],
    ),
  );

  List<Widget> _body(BuildContext context, InboxState state) {
    final l10n = appText;
    final bloc = context.read<InboxBloc>();
    switch (state) {
      case InboxInitial() || InboxLoading():
        return [SliverToBoxAdapter(child: _skeleton(7))];
      case InboxFailure(:final failure):
        return [
          SliverToBoxAdapter(
            child: PageFailure(
              title: l10n.notificationsInboxUnavailableTitle,
              failure: failure,
              onRetry: () => bloc.add(const InboxRetried()),
            ),
          ),
        ];
      case InboxLoaded():
        return [
          if (state.isEmpty)
            SliverToBoxAdapter(
              child: EmptyState(
                icon: Icons.notifications_none_rounded,
                title: l10n.notificationsInboxEmptyTitle,
                message: l10n.notificationsInboxEmptyMessage,
              ),
            ),
          SliverList.builder(
            itemCount: state.items.length,
            findChildIndexCallback: _indexFinder({
              for (var i = 0; i < state.items.length; i++) state.items[i].id: i,
            }),
            itemBuilder: (context, index) {
              final item = state.items[index];
              return EntranceAnimation(
                id: item.id,
                index: index,
                child: _row(
                  item,
                  key: ValueKey(item.id),
                  onTap: () => bloc.add(InboxNotificationOpened(item)),
                ),
              );
            },
          ),
          SliverPaginationFooter(
            hasMore: state.hasMore,
            loading: state.loadingMore,
            failure: state.loadMoreFailure,
            onRetry: () => bloc.add(const InboxLoadMoreRetried()),
            skeleton: _skeleton(2),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 10)),
        ];
    }
  }
}

/// Maps a row key (an [EntranceAnimation] keyed by item id) to the row's new
/// index, so a moved row keeps its element instead of being rebuilt.
int? Function(Key) _indexFinder(Map<int, int> indexById) => (key) {
  if (key is! ValueKey<Object>) return null;
  final value = key.value;
  return value is int ? indexById[value] : null;
};

class _CategoryTabs extends StatelessWidget {
  const _CategoryTabs({required this.selected, required this.onSelected});

  final NotificationCategory selected;
  final ValueChanged<NotificationCategory> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return LuvzyTabs<NotificationCategory>(
      expand: false,
      items: [
        for (final category in NotificationCategory.values)
          LuvzyTab(
            value: category,
            label: switch (category) {
              NotificationCategory.all => l10n.notificationsCategoryAll,
              NotificationCategory.matches => l10n.notificationsCategoryMatches,
              NotificationCategory.chats => l10n.notificationsCategoryChats,
              NotificationCategory.calls => l10n.notificationsCategoryCalls,
              NotificationCategory.system => l10n.notificationsCategorySystem,
            },
          ),
      ],
      selected: selected,
      onSelected: onSelected,
    );
  }
}
