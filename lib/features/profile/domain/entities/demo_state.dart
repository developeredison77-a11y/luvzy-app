import 'package:flutter/foundation.dart';

enum DemoRole { boy, girl }

/// Small amount of device-local state that has no backend equivalent yet:
/// notification/quiet preferences. Everything else (profile, chat, likes,
/// wallet, earnings, stories, blocks and reports) comes from the API.
@immutable
class DemoState {
  const DemoState({
    required this.signedIn,
    required this.role,
    required this.name,
    required this.city,
    required this.contact,
    required this.readNotifications,
    required this.settings,
  });

  factory DemoState.initial() => const DemoState(
    signedIn: false,
    role: DemoRole.boy,
    name: 'LUVZY Member',
    city: '',
    contact: '',
    readNotifications: [],
    settings: {
      'discoverable': true,
      'notifications': true,
      'online': true,
      'quiet': false,
    },
  );

  final bool signedIn;
  final DemoRole role;
  final String name;
  final String city;
  final String contact;
  final List<int> readNotifications;
  final Map<String, bool> settings;

  bool get notificationBadgesVisible =>
      settings['notifications'] == true && settings['quiet'] != true;

  DemoState copyWith({
    bool? signedIn,
    DemoRole? role,
    String? name,
    String? city,
    String? contact,
    List<int>? readNotifications,
    Map<String, bool>? settings,
  }) => DemoState(
    signedIn: signedIn ?? this.signedIn,
    role: role ?? this.role,
    name: name ?? this.name,
    city: city ?? this.city,
    contact: contact ?? this.contact,
    readNotifications: readNotifications ?? this.readNotifications,
    settings: settings ?? this.settings,
  );

  Map<String, Object?> toJson() => {
    'signedIn': signedIn,
    'role': role.name,
    'name': name,
    'city': city,
    'readNotifications': readNotifications,
    'settings': settings,
  };

  factory DemoState.fromJson(Map<String, Object?> json) {
    List<int> ints(String key) => (json[key] as List? ?? const [])
        .whereType<num>()
        .map((value) => value.toInt())
        .toList();
    return DemoState(
      signedIn: json['signedIn'] as bool? ?? false,
      role: DemoRole.values.firstWhere(
        (item) => item.name == json['role'],
        orElse: () => DemoRole.boy,
      ),
      name: json['name'] as String? ?? 'LUVZY Member',
      city: json['city'] as String? ?? '',
      contact: '',
      readNotifications: ints('readNotifications'),
      settings: {
        ...DemoState.initial().settings,
        for (final entry in (json['settings'] as Map? ?? const {}).entries)
          if (entry.value is bool) '${entry.key}': entry.value as bool,
      },
    );
  }
}
