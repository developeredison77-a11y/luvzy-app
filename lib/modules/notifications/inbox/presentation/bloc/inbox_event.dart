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

/// The reader is near the end of the list: loads the next page. Ignored
/// while one is in flight, at the end, and while a failure waits for Retry.
final class InboxLoadMoreRequested extends InboxEvent {
  const InboxLoadMoreRequested();
}

/// Retries the next page after it failed.
final class InboxLoadMoreRetried extends InboxEvent {
  const InboxLoadMoreRetried();
}

/// Pull to refresh, or the server said the inbox changed: merges a fresh
/// first page into the head, keeping the loaded rows on screen.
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
