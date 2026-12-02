import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/app_notification.dart';

/// One page of the inbox as the screen holds it.
sealed class InboxPageSlot extends Equatable {
  const InboxPageSlot();

  @override
  List<Object?> get props => [];
}

final class InboxPageLoading extends InboxPageSlot {
  const InboxPageLoading();
}

final class InboxPageLoaded extends InboxPageSlot {
  const InboxPageLoaded(this.page);

  final NotificationPage page;

  @override
  List<Object?> get props => [page];
}

/// This page failed; it can be retried on its own.
final class InboxPageFailed extends InboxPageSlot {
  const InboxPageFailed(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

sealed class InboxState extends Equatable {
  const InboxState(this.category);

  final NotificationCategory category;

  @override
  List<Object?> get props => [category];
}

final class InboxInitial extends InboxState {
  const InboxInitial() : super(NotificationCategory.all);
}

final class InboxLoading extends InboxState {
  const InboxLoading(super.category);
}

/// The first page could not be loaded.
final class InboxFailure extends InboxState {
  const InboxFailure(super.category, this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [category, failure];
}

class InboxLoaded extends InboxState {
  const InboxLoaded(
    super.category, {
    required this.pages,
    this.actionInProgress = false,
  });

  /// Pages 1..n, in order.
  final List<InboxPageSlot> pages;

  /// Marking read is in flight (no double submissions).
  final bool actionInProgress;

  /// Every loaded page's notifications in order; a notification that moved
  /// to the next page while paging is shown once.
  List<AppNotification> get items {
    final seen = <int>{};
    return [
      for (final slot in pages)
        if (slot is InboxPageLoaded)
          for (final item in slot.page.items)
            if (seen.add(item.id)) item,
    ];
  }

  NotificationPage? get _firstPage => switch (pages.firstOrNull) {
    InboxPageLoaded(:final page) => page,
    _ => null,
  };

  /// Unread notifications in the whole inbox.
  int get unreadCount =>
      _firstPage?.unreadCount ?? items.where((item) => item.isUnread).length;

  /// The last page the server has, from the newest answer held.
  int get lastPage {
    for (final slot in pages.reversed) {
      if (slot is InboxPageLoaded) return slot.page.lastPage;
    }
    return 1;
  }

  bool get isLoadingPage => pages.any((slot) => slot is InboxPageLoading);

  bool get hasFailedPage => pages.any((slot) => slot is InboxPageFailed);

  bool get canLoadMore =>
      !isLoadingPage && !hasFailedPage && pages.length < lastPage;

  bool get isEmpty => items.isEmpty && !isLoadingPage && !hasFailedPage;

  @override
  List<Object?> get props => [category, pages, actionInProgress];
}

/// Everything was marked read (shown once as a toast).
final class InboxAllMarkedRead extends InboxLoaded {
  const InboxAllMarkedRead(super.category, {required super.pages});
}

/// Marking read failed (shown once as a toast).
final class InboxActionFailed extends InboxLoaded {
  const InboxActionFailed(
    super.category, {
    required super.pages,
    required this.failure,
  });

  final Failure failure;

  @override
  List<Object?> get props => [...super.props, failure];
}
