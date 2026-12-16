import '../../../domain/entities/app_notification.dart';

/// Layout-only content for the inbox loading skeleton: the page draws its
/// real rows with these notifications and a `PageSkeleton` paints them as
/// bones. Nothing here is shown as content; it only gives the text the length
/// real text has. The photo is null, so no request is made.
abstract final class InboxPlaceholders {
  static const _people = ['Kavya Iyer', 'Meera', 'Diya', 'Naina'];

  /// The notification at [index]: a member's, then a system one, and so on;
  /// the first two are unread.
  static AppNotification notification(int index) {
    final person = index % 3 != 2;
    return AppNotification(
      id: -(index + 1),
      title: person ? 'New message from ${_people[index % 4]}' : 'Welcome',
      message: person
          // One line, as most notification texts are: a two-line one makes
          // every row taller than the loaded rows.
          ? 'Hey, how was your day? Talk soon.'
          : 'Complete your profile today.',
      category: person
          ? NotificationCategory.chats
          : NotificationCategory.system,
      person: person ? NotificationPerson(name: _people[index % 4]) : null,
      readAt: index < 2 ? null : DateTime(2026, 12, 1),
      createdAt: DateTime(2026, 12, 1, 9 + index),
    );
  }
}
