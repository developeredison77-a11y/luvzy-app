import 'package:luvzy_app/modules/earnings/data/datasources/earnings_remote_data_source.dart';
import 'package:luvzy_app/modules/earnings/data/repositories/earnings_repository_impl.dart';
import 'package:luvzy_app/modules/earnings/domain/usecases/cancel_withdrawal.dart';
import 'package:luvzy_app/modules/earnings/domain/usecases/create_withdrawal.dart';
import 'package:luvzy_app/modules/earnings/domain/usecases/get_earnings_chart.dart';
import 'package:luvzy_app/modules/earnings/domain/usecases/get_earnings_overview.dart';
import 'package:luvzy_app/modules/earnings/domain/usecases/get_earnings_statistics.dart';
import 'package:luvzy_app/modules/earnings/domain/usecases/get_earnings_transactions.dart';
import 'package:luvzy_app/modules/earnings/domain/usecases/get_payout_account.dart';
import 'package:luvzy_app/modules/earnings/domain/usecases/get_withdrawal_eligibility.dart';
import 'package:luvzy_app/modules/earnings/domain/usecases/get_withdrawals.dart';
import 'package:luvzy_app/modules/earnings/domain/usecases/save_payout_account.dart';
import 'package:luvzy_app/modules/earnings/domain/usecases/watch_earnings_changes.dart';
import 'package:luvzy_app/modules/earnings/earnings/presentation/bloc/earnings_bloc.dart';
import 'package:luvzy_app/modules/earnings/payout_account/presentation/bloc/payout_account_bloc.dart';
import 'package:luvzy_app/modules/earnings/withdraw/presentation/bloc/withdraw_bloc.dart';

import '../core/fake_http_adapter.dart';
import '../support/module_test_kit.dart';

/// A server `payout_account` payload.
Map<String, Object?> payoutJson({String status = 'verified'}) => {
  'id': 3,
  'bank_name': 'HDFC',
  'account_holder_name': 'Asha Rao',
  'masked_account_number': '••••1234',
  'ifsc_code': 'HDFC0001234',
  'verification_status': status,
  'verified_at': null,
};

/// The fee fields of a withdrawal of 4363.23 at 5%.
const feeAppliedJson = <String, Object?>{
  'gross_amount': '4363.23',
  'service_fee_percent': '5.00',
  'service_fee_amount': '218.16',
  'handling_charge_amount': '0.00',
  'net_amount': '4145.07',
  'fee_applied': true,
};

/// The eligibility `withdrawal_fee` of a server charging [basisPoints].
Map<String, Object?> withdrawalFeeJson(int basisPoints, String percent) => {
  'service_fee_basis_points': basisPoints,
  'service_fee_percent': percent,
  'handling_charge': '0.00',
  'rounding': 'half_up_paise',
};

/// A server withdrawal payload.
Map<String, Object?> withdrawalJson(int id, String amount, String status) => {
  'id': id,
  'reference': 'WD-$id',
  'amount': amount,
  'currency': 'INR',
  'status': status,
  'requested_at': '2026-11-18T10:00:00+05:30',
  'processed_at': null,
  'completed_at': null,
  'cancelled_at': null,
  'settlement_reference': null,
  'payout_method': {'bank_name': 'HDFC', 'masked_account_number': '••••1234'},
  'host_message': status == 'rejected' ? 'Name mismatch' : null,
  'rejection_reason': status == 'rejected' ? 'Name mismatch' : null,
  'can_cancel': status == 'pending',
};

/// Answers every `/host/*` read of a host's earnings page: overview,
/// statistics, chart, eligibility, payout account, activity and withdrawals.
/// Activity has [transactionPages] pages (`page` in the query).
void stubHostEarnings(
  FakeHttpAdapter adapter, {
  bool eligible = true,
  Map<String, Object?>? payout,
  bool noPayout = false,
  int transactionPages = 2,
  Map<String, Object?>? withdrawalFee,
}) {
  adapter
    ..reply('GET', '/host/earnings/overview', 200, {
      'data': {
        'currency': 'INR',
        'withdrawable_balance': '1240.50',
        'lifetime_earnings': '5000.00',
        'total_withdrawn': '3000.00',
        'reserved_withdrawals': '0.00',
        'earnings_data_available': true,
        'withdrawal': {'minimum_amount': '500.00', 'is_eligible': eligible},
      },
    })
    ..reply('GET', '/host/earnings/statistics', 200, {
      'data': {
        'today': {
          'amount': '120.00',
          'previous_period_amount': '100.00',
          'growth_percentage': 20,
          'status': 'available',
        },
        'this_week': {
          'amount': '640.00',
          'previous_period_amount': '800.00',
          'growth_percentage': -20,
          'status': 'available',
        },
        'this_month': {
          'amount': '2100.00',
          'previous_period_amount': null,
          'growth_percentage': null,
          'status': 'available',
        },
      },
    })
    ..reply('GET', '/host/earnings/chart', 200, {
      'data': {
        'period': '7d',
        'total_earnings': '640.00',
        'points': [
          {'date': '2026-11-13', 'label': '13 Nov', 'earnings_amount': '0.00'},
          {
            'date': '2026-11-14',
            'label': '14 Nov',
            'earnings_amount': '1500.00',
          },
          {
            'date': '2026-11-15',
            'label': '15 Nov',
            'earnings_amount': '250.00',
          },
        ],
      },
    })
    ..reply('GET', '/host/withdrawals/eligibility', 200, {
      'data': {
        'is_eligible': eligible,
        'minimum_withdrawal': '500.00',
        'maximum_withdrawal': '1240.50',
        'withdrawable_balance': '1240.50',
        'checks': [
          {
            'key': 'payout_account',
            'label': 'Valid payout account added',
            'passed': !noPayout,
          },
        ],
        'blocking_reasons': eligible ? [] : ['Payout account verified'],
        'withdrawal_fee': ?withdrawalFee,
      },
    })
    ..reply('GET', '/host/payout-account', 200, {
      'data': {'payout_account': noPayout ? null : payout ?? payoutJson()},
    })
    ..on('GET', '/host/earnings/transactions', (request) {
      final page = int.parse(request.uri.queryParameters['page'] ?? '1');
      return FakeResponse.json(200, {
        'data': {
          'data': [
            {
              'transaction_id': '${page}1',
              'type': page == 1 ? 'video' : 'chat',
              'host_earnings': 1250,
              'finalized_amount': 1250,
              'date': '2026-11-1${page}T10:00:00+05:30',
              'interaction_reference': 'call:7',
            },
          ],
          'current_page': page,
          'last_page': transactionPages,
        },
      });
    })
    ..reply('GET', '/host/withdrawals', 200, {
      'data': {
        'data': [
          withdrawalJson(2, '500.00', 'under_review'),
          withdrawalJson(1, '300.50', 'rejected'),
        ],
        'current_page': 1,
        'last_page': 1,
      },
    });
}

/// The earnings module over [kit]'s fake API: the real repository and
/// use cases, with blocs created on demand.
class EarningsRig {
  EarningsRig(this.kit)
    : repository = EarningsRepositoryImpl(
        EarningsRemoteDataSource(kit.api),
        kit.hub,
      );

  final ModuleTestKit kit;
  final EarningsRepositoryImpl repository;

  FakeHttpAdapter get adapter => kit.adapter;

  EarningsBloc earningsBloc() => EarningsBloc(
    getOverview: GetEarningsOverview(repository),
    getStatistics: GetEarningsStatistics(repository),
    getChart: GetEarningsChart(repository),
    getEligibility: GetWithdrawalEligibility(repository),
    getPayoutAccount: GetPayoutAccount(repository),
    getTransactions: GetEarningsTransactions(repository),
    getWithdrawals: GetWithdrawals(repository),
    cancelWithdrawal: CancelWithdrawal(repository),
    watchChanges: WatchEarningsChanges(repository),
  );

  WithdrawBloc withdrawBloc({String Function()? newKey}) => newKey == null
      ? WithdrawBloc(
          getEligibility: GetWithdrawalEligibility(repository),
          getPayoutAccount: GetPayoutAccount(repository),
          createWithdrawal: CreateWithdrawal(repository),
        )
      : WithdrawBloc(
          getEligibility: GetWithdrawalEligibility(repository),
          getPayoutAccount: GetPayoutAccount(repository),
          createWithdrawal: CreateWithdrawal(repository),
          newKey: newKey,
        );

  PayoutAccountBloc payoutAccountBloc() => PayoutAccountBloc(
    getAccount: GetPayoutAccount(repository),
    saveAccount: SavePayoutAccount(repository),
  );
}
