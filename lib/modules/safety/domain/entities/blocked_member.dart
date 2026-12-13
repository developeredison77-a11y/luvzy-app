import 'package:equatable/equatable.dart';

import '../../../../core/pagination/paged.dart';

/// How far a block goes: [chat] stops messages only, [all] blocks the member
/// on LUVZY (hidden from discovery both ways).
enum BlockScope {
  chat('chat'),
  all('all');

  const BlockScope(this.wireName);

  /// The value the API sends and accepts.
  final String wireName;

  /// [BlockScope.chat] for `chat`, otherwise [BlockScope.all] (an older API
  /// sends no scope and only lists full blocks).
  static BlockScope fromWire(Object? value) =>
      value == chat.wireName ? chat : all;
}

/// A member the signed-in member blocked.
class BlockedMember extends Equatable {
  const BlockedMember({
    required this.id,
    required this.name,
    this.age,
    this.photoUrl,
    this.blockedAt,
    this.scope = BlockScope.all,
  });

  final int id;
  final String name;
  final int? age;
  final String? photoUrl;
  final DateTime? blockedAt;
  final BlockScope scope;

  /// Messages only: the members can still see each other's profiles.
  bool get isChatOnly => scope == BlockScope.chat;

  /// A member can be listed once per scope.
  String get key => '$id:${scope.wireName}';

  @override
  List<Object?> get props => [id, name, age, photoUrl, blockedAt, scope];
}

/// One page of `GET /safety/blocked`.
class BlockedMembersPage extends Equatable implements Paged<BlockedMember> {
  const BlockedMembersPage({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.total,
  });

  @override
  final List<BlockedMember> items;
  @override
  final int currentPage;
  @override
  final int lastPage;
  @override
  final int total;

  @override
  List<Object?> get props => [items, currentPage, lastPage, total];
}
