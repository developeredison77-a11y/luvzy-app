import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/account_closure.dart';
import '../../../domain/usecases/close_account.dart';
import 'delete_account_event.dart';
import 'delete_account_state.dart';

/// Closes the member's account after the confirmation word is typed.
class DeleteAccountBloc extends Bloc<DeleteAccountEvent, DeleteAccountState> {
  DeleteAccountBloc({required CloseAccount closeAccount})
    : _closeAccount = closeAccount,
      super(const DeleteAccountEditing()) {
    on<DeleteAccountConfirmationChanged>(_onConfirmationChanged);
    on<DeleteAccountSubmitted>(_onSubmitted);
  }

  final CloseAccount _closeAccount;

  void _onConfirmationChanged(
    DeleteAccountConfirmationChanged event,
    Emitter<DeleteAccountState> emit,
  ) {
    final current = state;
    if (current is DeleteAccountSubmitting || current is DeleteAccountSuccess) {
      return;
    }
    final confirmed = AccountClosure.confirms(event.text);
    // A shown server error stays until the member changes the answer.
    if (current is DeleteAccountFailure && current.confirmed == confirmed) {
      return;
    }
    emit(DeleteAccountEditing(confirmed: confirmed));
  }

  Future<void> _onSubmitted(
    DeleteAccountSubmitted event,
    Emitter<DeleteAccountState> emit,
  ) async {
    if (!state.canSubmit) return;
    emit(const DeleteAccountSubmitting());
    try {
      final message = await _closeAccount(reason: event.reason);
      emit(DeleteAccountSuccess(serverMessage: message));
    } on Failure catch (failure) {
      emit(DeleteAccountFailure(failure));
    }
  }
}
