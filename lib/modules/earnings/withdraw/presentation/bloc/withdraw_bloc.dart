import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/utils/uuid.dart';
import '../../../domain/entities/payout_account.dart';
import '../../../domain/entities/withdrawal.dart';
import '../../../domain/usecases/create_withdrawal.dart';
import '../../../domain/usecases/get_payout_account.dart';
import '../../../domain/usecases/get_withdrawal_eligibility.dart';
import 'withdraw_event.dart';
import 'withdraw_state.dart';

/// Requests a withdrawal. The server decides eligibility, limits and the
/// payout; this bloc only checks the amount's shape, guards against double
/// submits and keeps one idempotency key per request.
class WithdrawBloc extends Bloc<WithdrawEvent, WithdrawState> {
  WithdrawBloc({
    required GetWithdrawalEligibility getEligibility,
    required GetPayoutAccount getPayoutAccount,
    required CreateWithdrawal createWithdrawal,
    String Function() newKey = uuidV4,
  }) : _getEligibility = getEligibility,
       _getPayoutAccount = getPayoutAccount,
       _createWithdrawal = createWithdrawal,
       _newKey = newKey,
       super(const WithdrawInitial()) {
    on<WithdrawStarted>((event, emit) => _load(emit));
    on<WithdrawRetried>((event, emit) => _load(emit));
    on<WithdrawSubmitted>(_onSubmitted);
  }

  /// The server's rule for `amount` (`StoreHostWithdrawalRequest`).
  static final amountPattern = RegExp(r'^(0|[1-9][0-9]{0,11})(\.[0-9]{1,2})?$');

  final GetWithdrawalEligibility _getEligibility;
  final GetPayoutAccount _getPayoutAccount;
  final CreateWithdrawal _createWithdrawal;
  final String Function() _newKey;

  /// A retry of the same request (same amount, same account) reuses its
  /// key, so a lost answer can never create two payouts.
  String? _key;
  String? _fingerprint;

  Future<void> _load(Emitter<WithdrawState> emit) async {
    emit(const WithdrawLoading());
    try {
      final results = await Future.wait<Object?>([
        _getEligibility(),
        _getPayoutAccount(),
      ]);
      emit(
        WithdrawReady(
          results[0]! as WithdrawalEligibility,
          results[1] as PayoutAccount?,
        ),
      );
    } on Failure catch (failure) {
      emit(WithdrawLoadFailed(failure));
    }
  }

  Future<void> _onSubmitted(
    WithdrawSubmitted event,
    Emitter<WithdrawState> emit,
  ) async {
    final current = state;
    if (current is! WithdrawForm || current is WithdrawSubmitting) return;
    final payout = current.payout;
    if (!current.canSubmit || payout == null) return;
    final amount = event.amount.trim();
    if (!amountPattern.hasMatch(amount)) {
      emit(
        WithdrawReady(
          current.eligibility,
          payout,
          amountIssue: WithdrawAmountIssue.invalid,
        ),
      );
      return;
    }
    // A quick check against the server's figures; the server decides.
    final value = double.parse(amount);
    final minimum = double.tryParse(current.eligibility.minimum ?? '');
    final available = double.tryParse(current.eligibility.withdrawable ?? '');
    final issue = minimum != null && value < minimum
        ? WithdrawAmountIssue.belowMinimum
        : available != null && value > available
        ? WithdrawAmountIssue.aboveAvailable
        : null;
    if (issue != null) {
      emit(WithdrawReady(current.eligibility, payout, amountIssue: issue));
      return;
    }
    final fingerprint = '$amount|${payout.id}';
    if (_fingerprint != fingerprint) {
      _fingerprint = fingerprint;
      _key = _newKey();
    }
    emit(WithdrawSubmitting(current.eligibility, payout));
    try {
      final WithdrawalRecord record = await _createWithdrawal(
        amount: amount,
        payoutAccountId: payout.id,
        idempotencyKey: _key ?? _newKey(),
        shownFee: current.eligibility.fee,
      );
      _fingerprint = null;
      _key = null;
      emit(WithdrawSucceeded(record));
    } on Failure catch (failure) {
      // An answer from the server settles this request; only a lost
      // connection keeps the key for the retry.
      if (failure.statusCode != null) {
        _fingerprint = null;
        _key = null;
      }
      // A refused amount may mean the fee or the limits changed: read them
      // again so the form shows the server's current figures.
      var eligibility = current.eligibility;
      if (failure.statusCode == 422 && failure.fieldError('amount') != null) {
        try {
          eligibility = await _getEligibility();
        } on Failure {
          // Keep the old figures; the refusal below is still shown.
        }
      }
      emit(WithdrawFailed(eligibility, payout, failure));
    }
  }
}
