import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/blocked_member.dart';

sealed class BlockMemberState extends Equatable {
  const BlockMemberState(this.scope);

  final BlockScope scope;

  @override
  List<Object?> get props => [scope];
}

final class BlockEditing extends BlockMemberState {
  const BlockEditing([super.scope = BlockScope.all]);
}

final class BlockSending extends BlockMemberState {
  const BlockSending(super.scope);
}

final class BlockFailed extends BlockMemberState {
  const BlockFailed(super.scope, this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [scope, failure];
}

final class BlockDone extends BlockMemberState {
  const BlockDone(super.scope);
}
