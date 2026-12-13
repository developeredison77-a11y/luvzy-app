import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// A general notification event from the native side.
class NotificationTapEvent {
  const NotificationTapEvent({
    required this.foreground,
    required this.link,
    this.notificationId,
    this.title = '',
    this.body = '',
  });

  /// True when the notification arrived while the app is on screen (it is
  /// shown in-app); false when the member tapped it in the system tray.
  final bool foreground;
  final String link;

  /// The inbox notification id; null when the push had none.
  final int? notificationId;
  final String title;
  final String body;

  static NotificationTapEvent? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final type = raw['type'];
    if (type != 'tap' && type != 'foreground') return null;
    final id = int.tryParse('${raw['nid'] ?? ''}');
    return NotificationTapEvent(
      foreground: type == 'foreground',
      link: '${raw['link'] ?? ''}',
      notificationId: id != null && id > 0 ? id : null,
      title: '${raw['title'] ?? ''}',
      body: '${raw['body'] ?? ''}',
    );
  }
}

/// Taps on general notifications, as the native side reports them.
///
/// Never throws and does nothing where the platform has no such side.
abstract class NotificationTapSource {
  /// The tap that launched the app (cold start), once; null otherwise.
  Future<NotificationTapEvent?> initialTap();

  /// Later taps (app in the background) and foreground arrivals.
  Stream<NotificationTapEvent> get events;
}

/// [NotificationTapSource] on Android over the `luvzy/notification_taps`
/// method channel and the `luvzy/notification_taps/events` event channel.
class MethodChannelNotificationTapSource implements NotificationTapSource {
  MethodChannelNotificationTapSource({bool? android})
    : _android = android ?? Platform.isAndroid;

  static const _channel = MethodChannel('luvzy/notification_taps');
  static const _events = EventChannel('luvzy/notification_taps/events');

  final bool _android;

  @override
  Future<NotificationTapEvent?> initialTap() async {
    if (!_android) return null;
    try {
      return NotificationTapEvent.fromMap(
        await _channel.invokeMethod<Object?>('initialTap'),
      );
    } catch (error) {
      debugPrint('Notification initial tap failed: $error');
      return null;
    }
  }

  @override
  Stream<NotificationTapEvent> get events {
    if (!_android) return const Stream.empty();
    return _events
        .receiveBroadcastStream()
        .map(NotificationTapEvent.fromMap)
        .where((event) => event != null)
        .cast<NotificationTapEvent>()
        .handleError(
          (Object error) =>
              debugPrint('Notification tap events failed: $error'),
        );
  }
}
