import 'package:equatable/equatable.dart';

import '../../../domain/entities/blocked_member.dart';

sealed class BlockMemberEvent extends Equatable {
  const BlockMemberEvent();

  @override
  List<Object?> get props => [];
}

final class BlockScopeSelected extends BlockMemberEvent {
  const BlockScopeSelected(this.scope);

  final BlockScope scope;

  @override
  List<Object?> get props => [scope];
}

final class BlockConfirmed extends BlockMemberEvent {
  const BlockConfirmed(this.userId);

  final int userId;

  @override
  List<Object?> get props => [userId];
}
