import 'package:equatable/equatable.dart';

/// The Notifications page tabs (backend `NotificationCategories::tabs()`).
enum NotificationCategory {
  all('all'),
  matches('matches'),
  chats('chats'),
  calls('calls'),
  system('system');

  const NotificationCategory(this.wireName);

  final String wireName;

  /// The category for [value], or null when unknown.
  static NotificationCategory? fromWire(Object? value) {
    for (final category in values) {
      if (category.wireName == value) return category;
    }
    return null;
  }
}

/// The member a notification is about, when the viewer may see them.
class NotificationPerson extends Equatable {
  const NotificationPerson({required this.name, this.id, this.photoUrl});

  final int? id;
  final String name;
  final String? photoUrl;

  @override
  List<Object?> get props => [id, name, photoUrl];
}

/// One in-app notification. [title] and [message] are rendered by the
/// server and shown as received.
class AppNotification extends Equatable {
  const AppNotification({
    required this.id,
    required this.title,
    required this.message,
    this.type,
    this.category,
    this.person,
    this.readAt,
    this.createdAt,
  });

  final int id;
  final String title;
  final String message;
  final String? type;
  final NotificationCategory? category;
  final NotificationPerson? person;
  final DateTime? readAt;
  final DateTime? createdAt;

  bool get isUnread => readAt == null;

  @override
  List<Object?> get props => [
    id,
    title,
    message,
    type,
    category,
    person,
    readAt,
    createdAt,
  ];
}

/// One page of the inbox (20 per page, newest first).
class NotificationPage extends Equatable {
  const NotificationPage({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    this.unreadCount,
    this.counts = const {},
  });

  final List<AppNotification> items;
  final int currentPage;
  final int lastPage;

  /// Unread notifications in the whole inbox, when the server sent it.
  final int? unreadCount;

  /// Every tab's total.
  final Map<NotificationCategory, int> counts;

  @override
  List<Object?> get props => [
    items,
    currentPage,
    lastPage,
    unreadCount,
    counts,
  ];
}
