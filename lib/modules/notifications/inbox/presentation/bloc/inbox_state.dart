import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/push/notification_links.dart';
import '../../../domain/entities/app_notification.dart';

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
    required this.items,
    required this.unreadCount,
    required this.hasMore,
    this.loadingMore = false,
    this.loadMoreFailure,
    this.actionInProgress = false,
  });

  /// Every loaded notification, newest first, each once.
  final List<AppNotification> items;

  /// Unread notifications in the whole inbox.
  final int unreadCount;

  /// The server may have older pages.
  final bool hasMore;

  /// The next page is on its way.
  final bool loadingMore;

  /// Why the next page failed; auto-load waits for Retry.
  final Failure? loadMoreFailure;

  /// Marking read is in flight (no double submissions).
  final bool actionInProgress;

  bool get isEmpty => items.isEmpty && !hasMore;

  @override
  List<Object?> get props => [
    category,
    items,
    unreadCount,
    hasMore,
    loadingMore,
    loadMoreFailure,
    actionInProgress,
  ];
}

/// Everything was marked read (shown once as a toast).
final class InboxAllMarkedRead extends InboxLoaded {
  const InboxAllMarkedRead(
    super.category, {
    required super.items,
    required super.unreadCount,
    required super.hasMore,
    super.loadingMore,
    super.loadMoreFailure,
  });
}

/// The member tapped a notification with a known link: the page opens
/// [destination] once.
final class InboxNavigationRequested extends InboxLoaded {
  const InboxNavigationRequested(
    super.category, {
    required super.items,
    required super.unreadCount,
    required super.hasMore,
    required this.destination,
    super.loadingMore,
    super.loadMoreFailure,
    super.actionInProgress,
  });

  final NotificationDestination destination;

  @override
  List<Object?> get props => [
    ...super.props,
    destination.path,
    destination.parent,
  ];
}

/// Marking read failed (shown once as a toast).
final class InboxActionFailed extends InboxLoaded {
  const InboxActionFailed(
    super.category, {
    required super.items,
    required super.unreadCount,
    required super.hasMore,
    required this.failure,
    super.loadingMore,
    super.loadMoreFailure,
  });

  final Failure failure;

  @override
  List<Object?> get props => [...super.props, failure];
}
