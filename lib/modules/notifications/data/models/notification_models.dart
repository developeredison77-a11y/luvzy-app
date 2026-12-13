import '../../../../core/api/api_support.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/app_notification.dart';

class AppNotificationModel extends AppNotification {
  const AppNotificationModel({
    required super.id,
    required super.title,
    required super.message,
    super.type,
    super.category,
    super.person,
    super.image,
    super.link,
    super.templateKey,
    super.expiresAt,
    super.readAt,
    super.createdAt,
  });

  factory AppNotificationModel.fromJson(Object? json) {
    final map = asMap(json);
    return AppNotificationModel(
      id: asInt(map['id']),
      title: asString(map['title']),
      message: asString(map['message']),
      type: asStringOrNull(map['type']),
      category: NotificationCategory.fromWire(map['category']),
      person: _person(map['person']),
      image: _image(map['image']),
      link: asStringOrNull(map['link']),
      templateKey: asStringOrNull(map['template_key']),
      expiresAt: asDate(map['expires_at']),
      readAt: asDate(map['read_at']),
      createdAt: asDate(map['created_at']),
    );
  }

  static String? _image(Object? json) {
    final url = asStringOrNull(json);
    return url == null || url.isEmpty ? null : ApiSupport.resolveMediaUrl(url);
  }

  static NotificationPerson? _person(Object? json) {
    if (json is! Map) return null;
    final map = asMap(json);
    final name = asStringOrNull(map['name']);
    if (name == null) return null;
    final photo = asStringOrNull(map['photo']);
    return NotificationPerson(
      id: asIntOrNull(map['id']),
      name: name,
      photoUrl: photo == null ? null : ApiSupport.resolveMediaUrl(photo),
    );
  }
}

class NotificationPageModel extends NotificationPage {
  const NotificationPageModel({
    required super.items,
    required super.currentPage,
    required super.lastPage,
    super.unreadCount,
    super.counts,
  });

  factory NotificationPageModel.fromJson(
    Map<String, Object?> json, {
    required int requestedPage,
  }) {
    final meta = asMap(json['meta']);
    final rawCounts = asMap(meta['counts']);
    return NotificationPageModel(
      items: asList(
        json['data'],
      ).map(AppNotificationModel.fromJson).toList(growable: false),
      currentPage: asInt(meta['current_page'], requestedPage),
      lastPage: asInt(meta['last_page'], 1),
      unreadCount: asIntOrNull(meta['unread_count']),
      counts: {
        for (final entry in rawCounts.entries)
          if (NotificationCategory.fromWire(entry.key) case final category?)
            category: asInt(entry.value),
      },
    );
  }
}
