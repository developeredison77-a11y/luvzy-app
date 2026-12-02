import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/usecases/block_member.dart';
import 'block_member_event.dart';
import 'block_member_state.dart';

/// The block sheet: pick how far to block, confirm, `POST /safety/blocked`.
class BlockMemberBloc extends Bloc<BlockMemberEvent, BlockMemberState> {
  BlockMemberBloc({required BlockMember blockMember})
    : _blockMember = blockMember,
      super(const BlockEditing()) {
    on<BlockScopeSelected>(_onScope);
    on<BlockConfirmed>(_onConfirmed);
  }

  final BlockMember _blockMember;

  bool get _locked => state is BlockSending || state is BlockDone;

  void _onScope(BlockScopeSelected event, Emitter<BlockMemberState> emit) {
    if (_locked) return;
    emit(BlockEditing(event.scope));
  }

  Future<void> _onConfirmed(
    BlockConfirmed event,
    Emitter<BlockMemberState> emit,
  ) async {
    if (_locked) return;
    final scope = state.scope;
    emit(BlockSending(scope));
    try {
      await _blockMember(event.userId, scope: scope);
      emit(BlockDone(scope));
    } on Failure catch (failure) {
      emit(BlockFailed(scope, failure));
    }
  }
}
