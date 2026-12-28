import 'package:equatable/equatable.dart';

import 'call_record.dart';

/// The online host the server picked for a Random Call.
class RandomMatchHost extends Equatable {
  const RandomMatchHost({
    required this.profileKey,
    required this.matchToken,
    required this.name,
    required this.age,
    required this.photoUrl,
    required this.online,
    required this.paidHost,
    required this.billable,
    required this.coinsPerMinute,
    this.userId,
  });

  /// The host's account id, for report and block; null when not sent.
  final int? userId;

  /// Opaque key that identifies the host in `POST /calls`. A new key is
  /// issued on every answer.
  final String profileKey;

  /// Opaque server token (valid about 10 minutes) that proves this match
  /// to the re-check. Never shown.
  final String matchToken;
  final String name;
  final int? age;
  final String? photoUrl;
  final bool online;
  final bool paidHost;

  /// Whether the call is charged (a free host's call is not).
  final bool billable;
  final int coinsPerMinute;

  @override
  List<Object?> get props => [
    profileKey,
    matchToken,
    name,
    age,
    photoUrl,
    online,
    paidHost,
    billable,
    coinsPerMinute,
    userId,
  ];
}

/// The server's answer to a Random Call search or re-check. Nothing is
/// charged and no call exists until the member's app places it.
class RandomMatch extends Equatable {
  const RandomMatch({
    required this.host,
    required this.type,
    this.orbitPhotos = const [],
    this.balance,
  });

  final RandomMatchHost host;
  final CallType type;

  /// Photos of other eligible hosts, for the searching animation.
  final List<String> orbitPhotos;
  final int? balance;

  @override
  List<Object?> get props => [host, type, orbitPhotos, balance];
}
