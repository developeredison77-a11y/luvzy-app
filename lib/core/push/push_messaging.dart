import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../api/api_support.dart';

/// This install's push id as the native side reports it.
class PushRegistration {
  const PushRegistration({required this.id, required this.appVersion});

  /// The Firebase installation id the server pushes to.
  final String id;
  final String appVersion;

  @override
  bool operator ==(Object other) =>
      other is PushRegistration &&
      other.id == id &&
      other.appVersion == appVersion;

  @override
  int get hashCode => Object.hash(id, appVersion);
}

/// The native push registration (Android: Firebase installation id).
///
/// Implementations never throw and do nothing where the platform has no
/// push side (other platforms, tests): [register] then returns null.
abstract class PushMessaging {
  /// Registers this install and returns its id; null when unsupported or
  /// when the native side could not register.
  Future<PushRegistration?> register();

  /// Removes this install's registration.
  Future<void> unregister();

  /// New ids, when the native side registers again.
  Stream<String> get registrations;
}

/// [PushMessaging] on Android over the `luvzy/push` method channel and the
/// `luvzy/push/registrations` event channel.
class MethodChannelPushMessaging implements PushMessaging {
  MethodChannelPushMessaging({bool? android, String Function()? apiBaseUrl})
    : _android = android ?? Platform.isAndroid,
      _apiBaseUrl = apiBaseUrl ?? (() => ApiSupport.baseUrl);

  static const _channel = MethodChannel('luvzy/push');
  static const _events = EventChannel('luvzy/push/registrations');

  final bool _android;
  final String Function() _apiBaseUrl;

  @override
  Future<PushRegistration?> register() async {
    if (!_android) return null;
    try {
      // The native side pins the decline URL to the API host.
      final host = Uri.tryParse(_apiBaseUrl())?.host ?? '';
      final result = await _channel.invokeMethod<Object?>('register', {
        if (host.isNotEmpty) 'apiHost': host,
      });
      if (result is! Map) return null;
      final id = result['id'];
      if (id is! String || id.isEmpty) return null;
      return PushRegistration(
        id: id,
        appVersion: '${result['appVersion'] ?? ''}',
      );
    } catch (error) {
      debugPrint('Push register failed: $error');
      return null;
    }
  }

  @override
  Future<void> unregister() async {
    if (!_android) return;
    try {
      await _channel.invokeMethod<void>('unregister');
    } catch (error) {
      debugPrint('Push unregister failed: $error');
    }
  }

  @override
  Stream<String> get registrations {
    if (!_android) return const Stream.empty();
    return _events
        .receiveBroadcastStream()
        .where((id) => id is String && id.isNotEmpty)
        .cast<String>()
        .handleError(
          (Object error) => debugPrint('Push registrations failed: $error'),
        );
  }
}
