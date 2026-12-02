import 'dart:async';

import 'package:equatable/equatable.dart';

import '../../../domain/entities/app_notification.dart';

sealed class InboxEvent extends Equatable {
  const InboxEvent();

  @override
  List<Object?> get props => [];
}

/// The page opened: load the first page and follow realtime changes.
final class InboxStarted extends InboxEvent {
  const InboxStarted();
}

/// Another tab: starts again from its first page.
final class InboxCategorySelected extends InboxEvent {
  const InboxCategorySelected(this.category);

  final NotificationCategory category;

  @override
  List<Object?> get props => [category];
}

/// Retry after the first page failed.
final class InboxRetried extends InboxEvent {
  const InboxRetried();
}

/// Reloads every page held and adds the next one.
final class InboxLoadMoreRequested extends InboxEvent {
  const InboxLoadMoreRequested();
}

/// Retries one failed page ([page] starts at 1).
final class InboxPageRetried extends InboxEvent {
  const InboxPageRetried(this.page);

  final int page;

  @override
  List<Object?> get props => [page];
}

/// Pull to refresh, or the server said the inbox changed: reloads every
/// page held, keeping the list on screen meanwhile.
final class InboxRefreshRequested extends InboxEvent {
  const InboxRefreshRequested({this.done});

  /// Completed when the refresh finished (pull to refresh waits for it).
  final Completer<void>? done;
}

/// The member opened a notification: an unread one is marked read.
final class InboxNotificationOpened extends InboxEvent {
  const InboxNotificationOpened(this.notification);

  final AppNotification notification;

  @override
  List<Object?> get props => [notification];
}

final class InboxMarkAllReadRequested extends InboxEvent {
  const InboxMarkAllReadRequested();
}
