import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/usecases/get_payout_account.dart';
import '../../../domain/usecases/save_payout_account.dart';
import 'payout_account_event.dart';
import 'payout_account_state.dart';

/// The host's bank account for payouts. The server stores the number
/// encrypted and answers with the masked number only; this bloc never
/// keeps a full number.
class PayoutAccountBloc extends Bloc<PayoutAccountEvent, PayoutAccountState> {
  PayoutAccountBloc({
    required GetPayoutAccount getAccount,
    required SavePayoutAccount saveAccount,
  }) : _getAccount = getAccount,
       _saveAccount = saveAccount,
       super(const PayoutAccountInitial()) {
    on<PayoutAccountStarted>((event, emit) => _load(emit));
    on<PayoutAccountRetried>((event, emit) => _load(emit));
    on<PayoutAccountSubmitted>(_onSubmitted);
  }

  final GetPayoutAccount _getAccount;
  final SavePayoutAccount _saveAccount;

  Future<void> _load(Emitter<PayoutAccountState> emit) async {
    emit(const PayoutAccountLoading());
    try {
      emit(PayoutAccountReady(await _getAccount()));
    } on Failure catch (failure) {
      emit(PayoutAccountLoadFailed(failure));
    }
  }

  Future<void> _onSubmitted(
    PayoutAccountSubmitted event,
    Emitter<PayoutAccountState> emit,
  ) async {
    final current = state;
    if (current is! PayoutAccountForm || current is PayoutAccountSaving) return;
    emit(PayoutAccountSaving(current.account));
    try {
      emit(
        PayoutAccountSaved(
          await _saveAccount(
            holderName: event.holderName,
            bankName: event.bankName,
            accountNumber: event.accountNumber,
            ifsc: event.ifsc,
          ),
        ),
      );
    } on Failure catch (failure) {
      emit(PayoutAccountSaveFailed(current.account, failure));
    }
  }
}
