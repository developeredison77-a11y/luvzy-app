import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/modules/earnings/domain/entities/payout_account.dart';
import 'package:luvzy_app/modules/earnings/domain/entities/withdrawal.dart';
import 'package:luvzy_app/modules/earnings/domain/repositories/earnings_repository.dart';
import 'package:luvzy_app/modules/earnings/domain/usecases/create_withdrawal.dart';
import 'package:luvzy_app/modules/earnings/domain/usecases/get_payout_account.dart';
import 'package:luvzy_app/modules/earnings/domain/usecases/get_withdrawal_eligibility.dart';
import 'package:luvzy_app/modules/earnings/withdraw/presentation/bloc/withdraw_event.dart';
import 'package:luvzy_app/modules/earnings/withdraw/presentation/bloc/withdraw_state.dart';
import 'package:luvzy_app/modules/earnings/data/datasources/earnings_remote_data_source.dart';
import 'package:luvzy_app/modules/earnings/data/models/earnings_models.dart';
import 'package:luvzy_app/modules/earnings/withdraw/presentation/bloc/withdraw_bloc.dart';

import '../../fakes/support/module_test_kit.dart';

class _WithdrawalRepository implements EarningsRepository {
  final keys = <String>[];
  final first = Completer<WithdrawalRecord>();
  @override
  Future<WithdrawalEligibility> eligibility() async =>
      const WithdrawalEligibility(eligible: true);
  @override
  Future<PayoutAccount?> payoutAccount() async => const PayoutAccount(
    id: 3,
    bankName: 'Bank',
    holderName: 'Test',
    maskedNumber: '****1234',
    ifsc: 'TEST0001234',
    verificationStatus: 'verified',
  );
  @override
  Future<WithdrawalRecord> createWithdrawal({
    required String amount,
    required int payoutAccountId,
    required String idempotencyKey,
    WithdrawalFee? shownFee,
  }) {
    keys.add(idempotencyKey);
    if (keys.length == 1) return first.future;
    return Future.value(
      const WithdrawalRecord(
        id: 1,
        reference: 'test',
        amount: '250',
        status: 'pending',
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('Unexpected operation');
}

void main() {
  test(
    'withdrawal sends amount and idempotency key, payout details remain body-only',
    () async {
      final kit = ModuleTestKit();
      addTearDown(kit.dispose);
      kit.adapter.reply('POST', '/host/withdrawals', 200, {'data': {}});
      kit.adapter.reply('POST', '/host/payout-account', 200, {'data': {}});
      final remote = EarningsRemoteDataSource(kit.api);
      await remote.createWithdrawal(
        amount: '250.50',
        payoutAccountId: 3,
        idempotencyKey: 'synthetic-key',
      );
      expect(kit.adapter.sent('POST', '/host/withdrawals').single.json, {
        'amount': '250.50',
        'payout_account_id': 3,
        'idempotency_key': 'synthetic-key',
      });
      await remote.savePayoutAccount(
        holderName: 'Test',
        bankName: 'Bank',
        accountNumber: '12345678',
        ifsc: 'TEST0001234',
      );
      final request = kit.adapter.sent('POST', '/host/payout-account').single;
      expect(request.uri.query, isEmpty);
      expect(request.json['account_number'], '12345678');
    },
  );

  test('server eligibility and masked payout data are retained', () {
    final eligibility = WithdrawalEligibilityModel.fromJson({
      'data': {
        'is_eligible': false,
        'minimum_withdrawal': '100.00',
        'withdrawable_balance': '20.50',
        'blocking_reasons': ['Pending review'],
      },
    });
    expect(eligibility.eligible, isFalse);
    expect(eligibility.minimum, '100.00');
    expect(eligibility.blockingReasons, ['Pending review']);
    final payout = PayoutAccountModel.fromJson({
      'id': 3,
      'masked_account_number': '****1234',
      'verification_status': 'pending',
    });
    expect(payout.maskedNumber, '****1234');
    expect(payout.verified, isFalse);
  });

  test('withdrawal amount rejects malformed values before submission', () {
    for (final value in ['-1', '1.234', '01', '1e3', '']) {
      expect(
        WithdrawBloc.amountPattern.hasMatch(value),
        isFalse,
        reason: value,
      );
    }
    for (final value in ['0', '250', '250.50']) {
      expect(WithdrawBloc.amountPattern.hasMatch(value), isTrue, reason: value);
    }
  });
  test(
    'lost withdrawal response retries with same key and guards duplicate submission',
    () async {
      final repo = _WithdrawalRepository();
      final bloc = WithdrawBloc(
        getEligibility: GetWithdrawalEligibility(repo),
        getPayoutAccount: GetPayoutAccount(repo),
        createWithdrawal: CreateWithdrawal(repo),
        newKey: () => 'request-key',
      );
      addTearDown(bloc.close);
      final ready = bloc.stream.firstWhere((state) => state is WithdrawReady);
      bloc.add(const WithdrawStarted());
      await ready;
      final submitting = bloc.stream.firstWhere(
        (state) => state is WithdrawSubmitting,
      );
      bloc.add(const WithdrawSubmitted('250'));
      await submitting;
      bloc.add(const WithdrawSubmitted('250'));
      await Future<void>.delayed(Duration.zero);
      expect(repo.keys, ['request-key']);
      final failed = bloc.stream.firstWhere((state) => state is WithdrawFailed);
      repo.first.completeError(const Failure(FailureKind.network));
      await failed;
      final success = bloc.stream.firstWhere(
        (state) => state is WithdrawSucceeded,
      );
      bloc.add(const WithdrawSubmitted('250'));
      await success;
      expect(repo.keys, ['request-key', 'request-key']);
    },
  );
}
