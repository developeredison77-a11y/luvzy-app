import 'package:flutter/foundation.dart';

import '../../../chat/domain/entities/chat_message.dart';
import '../../../wallet/domain/entities/withdrawal_request.dart';

enum DemoRole { boy, girl }

@immutable
class DemoState {
  const DemoState({
    required this.signedIn,
    required this.role,
    required this.name,
    required this.age,
    required this.city,
    required this.bio,
    required this.interests,
    required this.contact,
    required this.likes,
    required this.passes,
    required this.matches,
    required this.sentInterests,
    required this.blocked,
    required this.reports,
    required this.messages,
    required this.readNotifications,
    required this.settings,
    required this.walletCoins,
    required this.rewardCoins,
    required this.withdrawals,
    required this.coinHistory,
  });

  factory DemoState.initial() => const DemoState(
    signedIn: false,
    role: DemoRole.boy,
    name: 'LUVZY Member',
    age: 26,
    city: 'Bengaluru',
    bio: 'Here for thoughtful conversations and genuine connections.',
    interests: ['Music', 'Travel'],
    contact: '',
    likes: [],
    passes: [],
    matches: [],
    sentInterests: [],
    blocked: [],
    reports: [],
    messages: {},
    readNotifications: [],
    settings: {
      'discoverable': true,
      'notifications': true,
      'online': true,
      'quiet': false,
    },
    walletCoins: 320,
    rewardCoins: 18450,
    withdrawals: [],
    coinHistory: [],
  );

  final bool signedIn;
  final DemoRole role;
  final String name;
  final int age;
  final String city;
  final String bio;
  final List<String> interests;
  final String contact;
  final List<int> likes;
  final List<int> passes;
  final List<int> matches;
  final List<int> sentInterests;
  final List<int> blocked;
  final List<int> reports;
  final Map<int, List<ChatMessage>> messages;
  final List<int> readNotifications;
  final Map<String, bool> settings;
  final int walletCoins;
  final int rewardCoins;
  final List<WithdrawalRequest> withdrawals;
  final List<Map<String, Object?>> coinHistory;

  double get withdrawalAvailable =>
      (rewardCoins / 4 * 100).roundToDouble() / 100;
  bool get notificationBadgesVisible =>
      settings['notifications'] == true && settings['quiet'] != true;
  int get unreadNotifications =>
      3 - (readNotifications.length > 3 ? 3 : readNotifications.length);

  DemoState copyWith({
    bool? signedIn,
    DemoRole? role,
    String? name,
    int? age,
    String? city,
    String? bio,
    List<String>? interests,
    String? contact,
    List<int>? likes,
    List<int>? passes,
    List<int>? matches,
    List<int>? sentInterests,
    List<int>? blocked,
    List<int>? reports,
    Map<int, List<ChatMessage>>? messages,
    List<int>? readNotifications,
    Map<String, bool>? settings,
    int? walletCoins,
    int? rewardCoins,
    List<WithdrawalRequest>? withdrawals,
    List<Map<String, Object?>>? coinHistory,
  }) => DemoState(
    signedIn: signedIn ?? this.signedIn,
    role: role ?? this.role,
    name: name ?? this.name,
    age: age ?? this.age,
    city: city ?? this.city,
    bio: bio ?? this.bio,
    interests: interests ?? this.interests,
    contact: contact ?? this.contact,
    likes: likes ?? this.likes,
    passes: passes ?? this.passes,
    matches: matches ?? this.matches,
    sentInterests: sentInterests ?? this.sentInterests,
    blocked: blocked ?? this.blocked,
    reports: reports ?? this.reports,
    messages: messages ?? this.messages,
    readNotifications: readNotifications ?? this.readNotifications,
    settings: settings ?? this.settings,
    walletCoins: walletCoins ?? this.walletCoins,
    rewardCoins: rewardCoins ?? this.rewardCoins,
    withdrawals: withdrawals ?? this.withdrawals,
    coinHistory: coinHistory ?? this.coinHistory,
  );

  Map<String, Object?> toJson() => {
    'signedIn': signedIn,
    'role': role.name,
    'name': name,
    'age': age,
    'city': city,
    'bio': bio,
    'interests': interests,
    'likes': likes,
    'passes': passes,
    'matches': matches,
    'sentInterests': sentInterests,
    'blocked': blocked,
    'reports': reports,
    'messages': messages.map(
      (key, value) =>
          MapEntry('$key', value.map((item) => item.toJson()).toList()),
    ),
    'readNotifications': readNotifications,
    'settings': settings,
    'walletCoins': walletCoins,
    'rewardCoins': rewardCoins,
    'withdrawals': withdrawals.map((item) => item.toJson()).toList(),
    'coinHistory': coinHistory,
  };

  factory DemoState.fromJson(Map<String, Object?> json) {
    List<int> ints(String key) => (json[key] as List? ?? const [])
        .whereType<num>()
        .map((value) => value.toInt())
        .toList();
    final rawMessages = json['messages'] as Map? ?? const {};
    final messages = <int, List<ChatMessage>>{};
    for (final entry in rawMessages.entries) {
      final id = int.tryParse('${entry.key}');
      if (id == null) continue;
      messages[id] = (entry.value as List? ?? const [])
          .whereType<Map>()
          .map((item) => ChatMessage.fromJson(Map<String, Object?>.from(item)))
          .toList();
    }
    return DemoState(
      signedIn: json['signedIn'] as bool? ?? false,
      role: DemoRole.values.firstWhere(
        (item) => item.name == json['role'],
        orElse: () => DemoRole.boy,
      ),
      name: json['name'] as String? ?? 'LUVZY Member',
      age: (json['age'] as num?)?.toInt() ?? 26,
      city: json['city'] as String? ?? 'Bengaluru',
      bio: json['bio'] as String? ?? '',
      interests: (json['interests'] as List? ?? const [])
          .whereType<String>()
          .toList(),
      contact: '',
      likes: ints('likes'),
      passes: ints('passes'),
      matches: ints('matches'),
      sentInterests: ints('sentInterests'),
      blocked: ints('blocked'),
      reports: ints('reports'),
      messages: messages,
      readNotifications: ints('readNotifications'),
      settings: Map<String, bool>.from(json['settings'] as Map? ?? const {}),
      walletCoins: (json['walletCoins'] as num?)?.toInt() ?? 320,
      rewardCoins: (json['rewardCoins'] as num?)?.toInt() ?? 18450,
      withdrawals: (json['withdrawals'] as List? ?? const [])
          .whereType<Map>()
          .map(
            (item) =>
                WithdrawalRequest.fromJson(Map<String, Object?>.from(item)),
          )
          .toList(),
      coinHistory: (json['coinHistory'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, Object?>.from(item))
          .toList(),
    );
  }
}
