// Port of test/earnings_test.dart (commit 3b4607a): rupee formatting, the
// repository parsing, and the earnings, withdraw and payout account blocs.
// The old screen scenarios are in earnings_pages_test.dart.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/modules/earnings/data/models/earnings_models.dart';
import 'package:luvzy_app/modules/earnings/domain/entities/withdrawal.dart';
import 'package:luvzy_app/modules/earnings/earnings/presentation/bloc/earnings_bloc.dart';
import 'package:luvzy_app/modules/earnings/earnings/presentation/bloc/earnings_event.dart';
import 'package:luvzy_app/modules/earnings/earnings/presentation/bloc/earnings_state.dart';
import 'package:luvzy_app/modules/earnings/earnings/presentation/format/rupee_format.dart';
import 'package:luvzy_app/modules/earnings/payout_account/presentation/bloc/payout_account_event.dart';
import 'package:luvzy_app/modules/earnings/payout_account/presentation/bloc/payout_account_state.dart';
import 'package:luvzy_app/modules/earnings/withdraw/presentation/bloc/withdraw_event.dart';
import 'package:luvzy_app/modules/earnings/withdraw/presentation/bloc/withdraw_state.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/earnings/earnings_kit.dart';
import '../../fakes/support/module_test_kit.dart';

void main() {
  late EarningsRig rig;

  setUp(() => rig = EarningsRig(ModuleTestKit()));
  tearDown(() => rig.kit.dispose());

  test('rupee formatting handles whole, fractional, negative and missing', () {
    expect(formatRupees('en', '1240.50'), '₹1,240.50');
    expect(formatRupees('en', '5000.00'), '₹5,000.00');
    expect(formatRupees('en', 12.5), '₹12.50');
    expect(formatRupees('en', -12.5), '-₹12.50');
    expect(formatRupees('en', null), '—');
    expect(formatRupees('en', 'abc'), '—');
  });

  group('EarningsRepository', () {
    test('parses overview, statistics, chart and eligibility', () async {
      stubHostEarnings(rig.adapter);
      final overview = await rig.repository.overview();
      expect(overview.withdrawableBalance, '1240.50');
      expect(overview.lifetimeEarnings, '5000.00');
      expect(overview.totalWithdrawn, '3000.00');
      expect(overview.minimumWithdrawal, '500.00');
      expect(overview.canWithdraw, isTrue);
      expect(overview.dataAvailable, isTrue);
      final stats = await rig.repository.statistics();
      expect(stats.today.amount, '120.00');
      expect(stats.today.growth, 20);
      expect(stats.thisWeek.growth, -20);
      expect(stats.thisMonth.growth, isNull);
      final chart = await rig.repository.chart();
      expect(chart.total, '640.00');
      expect(chart.points.map((p) => p.amount), [0, 1500, 250]);
      expect(
        rig.adapter.sent('GET', '/host/earnings/chart').single.uri.query,
        'period=7d',
      );
      final eligibility = await rig.repository.eligibility();
      expect(eligibility.eligible, isTrue);
      expect(eligibility.maximum, '1240.50');
      expect(eligibility.checks.single.key, 'payout_account');
      expect(eligibility.checks.single.passed, isTrue);
    });

    test('parses the fee fields of eligibility and withdrawals', () {
      final eligibility = WithdrawalEligibilityModel.fromJson({
        'data': {'withdrawal_fee': withdrawalFeeJson(500, '5.00')},
      });
      expect(eligibility.fee.basisPoints, 500);
      expect(eligibility.fee.percent, '5.00');
      expect(eligibility.fee.handlingCharge, '0.00');
      final record = WithdrawalRecordModel.fromJson({
        ...withdrawalJson(1, '4363.23', 'pending'),
        ...feeAppliedJson,
      });
      expect(record.amount, '4363.23');
      expect(record.grossAmount, '4363.23');
      expect(record.serviceFeePercent, '5.00');
      expect(record.serviceFeeAmount, '218.16');
      expect(record.handlingChargeAmount, '0.00');
      expect(record.netAmount, '4145.07');
      expect(record.feeApplied, isTrue);
    });

    test('an older server without fee fields means no fee', () {
      final eligibility = WithdrawalEligibilityModel.fromJson({'data': {}});
      expect(eligibility.fee.enabled, isFalse);
      expect(eligibility.fee.preview('500'), isNull);
      final record = WithdrawalRecordModel.fromJson(
        withdrawalJson(1, '300.50', 'pending'),
      );
      expect(record.grossAmount, '300.50');
      expect(record.netAmount, '300.50');
      expect(record.serviceFeeAmount, '0.00');
      expect(record.handlingChargeAmount, '0.00');
      expect(record.feeApplied, isFalse);
    });

    test('previews the fee in whole paise, rounding half up', () {
      const fee = WithdrawalFee(basisPoints: 500, percent: '5.00');
      (int, int)? paise(String amount) {
        final preview = fee.preview(amount);
        return preview == null ? null : (preview.feePaise, preview.netPaise);
      }

      expect(paise('4363.23'), (21816, 414507));
      expect(paise('0.10'), (1, 9));
      expect(paise('0.09'), (0, 9));
      expect(paise('500'), (2500, 47500));
      expect(paise('500.'), (2500, 47500));
      expect(paise('500.5'), (2503, 47547));
      expect(paise(''), isNull);
      expect(paise('0'), isNull);
      expect(paise('1.234'), isNull);
      expect(paise('1..2'), isNull);
    });

    test('parses a per-call row with its minutes and reduction', () {
      final row = EarningsTransactionModel.fromJson({
        'transaction_id': 'call:7',
        'type': 'video',
        'host_earnings': 480,
        'finalized_amount': 480,
        'minutes': 3,
        'earned_paise': 720,
        'reduced_paise': 240,
        'duration_seconds': 125,
        'date': '2026-11-10T10:00:00+05:30',
        'interaction_reference': 'call:7',
      });
      expect(row.id, 'call:7');
      expect(row.amountPaise, 480);
      expect(row.minutes, 3);
      expect(row.earnedPaise, 720);
      expect(row.reducedPaise, 240);
      expect(row.durationSeconds, 125);
      final open = EarningsTransactionModel.fromJson({
        'transaction_id': 'call:8',
        'type': 'audio',
        'host_earnings': 120,
        'minutes': 1,
        'earned_paise': 120,
        'reduced_paise': 0,
        'duration_seconds': null,
      });
      expect(open.durationSeconds, isNull);
      expect(open.reducedPaise, 0);
    });

    test('parses nested paginators and the payout account', () async {
      stubHostEarnings(rig.adapter);
      final transactions = await rig.repository.transactions();
      expect(transactions.page.hasMore, isTrue);
      expect(transactions.items.single.amountPaise / 100, 12.5);
      expect(transactions.items.single.type, 'video');
      // Activity is asked for as one row per call.
      expect(
        rig.adapter
            .sent('GET', '/host/earnings/transactions')
            .single
            .uri
            .queryParameters['group'],
        'call',
      );
      // An older per-minute row has no call details.
      expect(transactions.items.single.minutes, isNull);
      expect(transactions.items.single.earnedPaise, isNull);
      final withdrawals = await rig.repository.withdrawals();
      expect(withdrawals.items.first.status, 'under_review');
      expect(withdrawals.items.last.rejectionReason, 'Name mismatch');
      expect(withdrawals.items.last.hostMessage, 'Name mismatch');
      expect(withdrawals.items.last.canCancel, isFalse);
      expect(withdrawals.items.last.cancelledAt, isNull);
      expect(withdrawals.page.hasMore, isFalse);
      final account = await rig.repository.payoutAccount();
      expect(account?.maskedNumber, '••••1234');
      expect(account?.verified, isTrue);
    });

    test('no payout account yields null', () async {
      rig.adapter.reply('GET', '/host/payout-account', 200, {
        'data': {'payout_account': null},
      });
      expect(await rig.repository.payoutAccount(), isNull);
    });

    test(
      'saves a payout account and creates a withdrawal with the right bodies',
      () async {
        rig.adapter
          ..reply('POST', '/host/payout-account', 201, {
            'data': {'payout_account': payoutJson(status: 'pending')},
          })
          ..reply('POST', '/host/withdrawals', 201, {
            'data': withdrawalJson(9, '500.00', 'pending'),
          });
        final account = await rig.repository.savePayoutAccount(
          holderName: 'Asha Rao',
          bankName: 'HDFC',
          accountNumber: '123456789012',
          ifsc: 'HDFC0001234',
        );
        expect(account.verified, isFalse);
        expect(rig.adapter.sent('POST', '/host/payout-account').single.json, {
          'account_holder_name': 'Asha Rao',
          'bank_name': 'HDFC',
          'account_number': '123456789012',
          'ifsc_code': 'HDFC0001234',
        });
        final record = await rig.repository.createWithdrawal(
          amount: '500.00',
          payoutAccountId: 3,
          idempotencyKey: 'abcdefghijklmnop',
        );
        expect(record.reference, 'WD-9');
        expect(rig.adapter.sent('POST', '/host/withdrawals').single.json, {
          'amount': '500.00',
          'payout_account_id': 3,
          'idempotency_key': 'abcdefghijklmnop',
        });
      },
    );
  });

  group('EarningsBloc', () {
    test('a non-host gets a 403 error', () async {
      rig.adapter.reply('GET', '/host/earnings/overview', 403, {
        'message': 'You are not allowed to do that.',
      });
      final bloc = rig.earningsBloc();
      addTearDown(bloc.close);
      final failed = bloc.stream.firstWhere((s) => s is EarningsFailure);
      bloc.add(const EarningsStarted());
      final state = await failed as EarningsFailure;
      expect(state.notHost, isTrue);
      expect(state.failure.kind, FailureKind.forbidden);
      expect(state.failure.statusCode, 403);
      expect(state.failure.serverMessage, 'You are not allowed to do that.');
      // The overview tells a non-host first; nothing else is requested.
      expect(rig.adapter.requests, hasLength(1));
    });

    test('another failure is not the non-host state', () async {
      rig.adapter.reply('GET', '/host/earnings/overview', 500, {
        'message': 'Boom.',
      });
      final bloc = rig.earningsBloc();
      addTearDown(bloc.close);
      final failed = bloc.stream.firstWhere((s) => s is EarningsFailure);
      bloc.add(const EarningsStarted());
      final state = await failed as EarningsFailure;
      expect(state.notHost, isFalse);
      expect(state.failure.serverMessage, 'Boom.');
    });

    test('loads more transactions without losing the first page', () async {
      stubHostEarnings(rig.adapter);
      final bloc = rig.earningsBloc();
      addTearDown(bloc.close);
      final loaded = bloc.stream.firstWhere((s) => s is EarningsLoaded);
      bloc.add(const EarningsStarted());
      final first = await loaded as EarningsLoaded;
      expect(first.transactions.items.map((t) => t.type), ['video']);
      expect(first.transactions.hasMore, isTrue);

      final more = bloc.stream.firstWhere(
        (s) => s is EarningsLoaded && s.transactions.items.length == 2,
      );
      bloc.add(const EarningsMoreTransactionsRequested());
      final state = await more as EarningsLoaded;
      expect(state.transactions.items.map((t) => t.type), ['video', 'chat']);
      expect(state.transactions.hasMore, isFalse);
      expect(state.transactions.loadingMore, isFalse);
      expect(
        rig.adapter
            .sent('GET', '/host/earnings/transactions')
            .map((r) => r.uri.queryParameters['page']),
        ['1', '2'],
      );
      // The rest of the page is the one already shown.
      expect(state.data, first.data);
      expect(state.withdrawals, first.withdrawals);
    });

    test(
      'a failed load more keeps the shown items and reports the failure',
      () async {
        stubHostEarnings(rig.adapter);
        final bloc = rig.earningsBloc();
        addTearDown(bloc.close);
        final loaded = bloc.stream.firstWhere((s) => s is EarningsLoaded);
        bloc.add(const EarningsStarted());
        await loaded;
        rig.adapter.on(
          'GET',
          '/host/earnings/transactions',
          (_) => FakeResponse.json(500, {'message': 'Later.'}),
        );
        final failed = bloc.stream.firstWhere(
          (s) => s is EarningsLoaded && s.transactions.moreFailure != null,
        );
        bloc.add(const EarningsMoreTransactionsRequested());
        final state = await failed as EarningsLoaded;
        expect(state.transactions.items, hasLength(1));
        expect(state.transactions.moreFailure?.serverMessage, 'Later.');
      },
    );
  });

  group('withdrawal cancel', () {
    test('the record reads host_message, cancelled_at and can_cancel', () {
      final record = WithdrawalRecordModel.fromJson({
        ...withdrawalJson(4, '200.00', 'cancelled'),
        'cancelled_at': '2026-11-19T09:30:00+05:30',
        'host_message': 'Hello',
      });
      expect(record.cancelledAt, DateTime.parse('2026-11-19T09:30:00+05:30'));
      expect(record.hostMessage, 'Hello');
      expect(record.canCancel, isFalse);
      // An older server sends neither field.
      final old = WithdrawalRecordModel.fromJson({
        'id': 1,
        'reference': 'x',
        'amount': '1',
        'status': 'pending',
      });
      expect(old.canCancel, isFalse);
      expect(old.hostMessage, isNull);
      expect(old.cancelledAt, isNull);
      expect(
        WithdrawalRecordModel.fromJson(
          withdrawalJson(5, '1', 'pending'),
        ).canCancel,
        isTrue,
      );
    });

    void stubPending() {
      stubHostEarnings(rig.adapter);
      rig.adapter.reply('GET', '/host/withdrawals', 200, {
        'data': {
          'data': [
            withdrawalJson(5, '200.00', 'pending'),
            withdrawalJson(1, '300.50', 'rejected'),
          ],
          'current_page': 1,
          'last_page': 1,
        },
      });
    }

    Future<EarningsLoaded> withdrawalsReady(EarningsBloc bloc) async {
      final loaded = bloc.stream.firstWhere(
        (s) =>
            s is EarningsLoaded &&
            s.withdrawals.status == EarningsListStatus.ready,
      );
      bloc.add(const EarningsStarted());
      await bloc.stream.firstWhere((s) => s is EarningsLoaded);
      bloc.add(const EarningsWithdrawalsOpened());
      return await loaded as EarningsLoaded;
    }

    test(
      'success sends one POST, swaps the row and refreshes the balances',
      () async {
        stubPending();
        rig.adapter.reply('POST', '/host/withdrawals/5/cancel', 200, {
          'data': {
            ...withdrawalJson(5, '200.00', 'cancelled'),
            'cancelled_at': '2026-11-19T09:30:00+05:30',
          },
        });
        final bloc = rig.earningsBloc();
        addTearDown(bloc.close);
        final first = await withdrawalsReady(bloc);
        expect(first.withdrawals.items.first.canCancel, isTrue);
        final overviewsBefore = rig.adapter
            .sent('GET', '/host/earnings/overview')
            .length;

        final states = <EarningsLoaded>[];
        final sub = bloc.stream.listen((s) {
          if (s is EarningsLoaded) states.add(s);
        });
        addTearDown(sub.cancel);
        final done = bloc.stream.firstWhere(
          (s) =>
              s is EarningsLoaded &&
              s.cancelNotice == WithdrawalCancelNotice.cancelled,
        );
        bloc.add(const EarningsWithdrawalCancelRequested(5));
        final state = await done as EarningsLoaded;
        expect(state.cancellingId, isNull);
        expect(state.withdrawals.items.first.status, 'cancelled');
        expect(state.withdrawals.items.first.canCancel, isFalse);
        expect(state.withdrawals.items.first.cancelledAt, isNotNull);
        expect(state.withdrawals.items, hasLength(2));
        expect(states.first.cancellingId, 5);

        final dismissed = bloc.stream.firstWhere(
          (s) =>
              s is EarningsLoaded &&
              s.cancelNotice == WithdrawalCancelNotice.idle,
        );
        bloc.add(const EarningsCancelNoticeDismissed());
        await dismissed;
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(
          rig.adapter.sent('POST', '/host/withdrawals/5/cancel'),
          hasLength(1),
        );
        expect(
          rig.adapter.sent('POST', '/host/withdrawals/5/cancel').single.body,
          anyOf(isNull, isEmpty, '{}'),
        );
        expect(
          rig.adapter.sent('GET', '/host/earnings/overview').length,
          greaterThan(overviewsBefore),
        );
      },
    );

    test(
      'a refused cancel (422) shows the failed notice and keeps the row',
      () async {
        stubPending();
        rig.adapter.reply('POST', '/host/withdrawals/5/cancel', 422, {
          'message': 'No.',
          'errors': {
            'withdrawal': [
              'This withdrawal request can no longer be cancelled.',
            ],
          },
        });
        final bloc = rig.earningsBloc();
        addTearDown(bloc.close);
        await withdrawalsReady(bloc);
        final listReadsBefore = rig.adapter
            .sent('GET', '/host/withdrawals')
            .length;
        final failed = bloc.stream.firstWhere(
          (s) =>
              s is EarningsLoaded &&
              s.cancelNotice == WithdrawalCancelNotice.failed,
        );
        bloc.add(const EarningsWithdrawalCancelRequested(5));
        final state = await failed as EarningsLoaded;
        expect(state.cancelFailure, isNotNull);
        expect(state.cancellingId, isNull);
        expect(state.withdrawals.items.first.status, 'pending');
        expect(state.withdrawals.items.first.canCancel, isTrue);
        expect(
          state.cancelFailure?.fieldError('withdrawal'),
          'This withdrawal request can no longer be cancelled.',
        );
        // The server answered, so the list and balances are read again to
        // show the request's real status.
        await pumpEventQueue();
        expect(
          rig.adapter.sent('GET', '/host/withdrawals').length,
          greaterThan(listReadsBefore),
        );
      },
    );

    test('a second tap while one cancel runs sends no second POST', () async {
      stubPending();
      final gate = Completer<void>();
      rig.adapter.on('POST', '/host/withdrawals/5/cancel', (_) async {
        await gate.future;
        return FakeResponse.json(200, {
          'data': withdrawalJson(5, '200.00', 'cancelled'),
        });
      });
      final bloc = rig.earningsBloc();
      addTearDown(bloc.close);
      await withdrawalsReady(bloc);
      final running = bloc.stream.firstWhere(
        (s) => s is EarningsLoaded && s.cancellingId == 5,
      );
      bloc.add(const EarningsWithdrawalCancelRequested(5));
      await running;
      bloc
        ..add(const EarningsWithdrawalCancelRequested(5))
        ..add(const EarningsWithdrawalCancelRequested(1));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final done = bloc.stream.firstWhere(
        (s) =>
            s is EarningsLoaded &&
            s.cancelNotice == WithdrawalCancelNotice.cancelled,
      );
      gate.complete();
      await done;
      expect(
        rig.adapter.sent('POST', '/host/withdrawals/5/cancel'),
        hasLength(1),
      );
      expect(rig.adapter.sent('POST', '/host/withdrawals/1/cancel'), isEmpty);
    });
  });

  group('WithdrawBloc', () {
    Future<void> ready(dynamic bloc) async {
      final loaded = (bloc.stream as Stream<WithdrawState>).firstWhere(
        (s) => s is WithdrawReady,
      );
      bloc.add(const WithdrawStarted());
      await loaded;
    }

    List<Object?> keys() => rig.adapter
        .sent('POST', '/host/withdrawals')
        .map((r) => r.json['idempotency_key'])
        .toList();

    test(
      'withdrawal retries reuse the key; a different amount gets a new one',
      () async {
        stubHostEarnings(rig.adapter);
        var attempts = 0;
        rig.adapter.on('POST', '/host/withdrawals', (request) {
          attempts++;
          if (attempts == 1) throw const SocketException('offline');
          return FakeResponse.json(201, {
            'data': withdrawalJson(
              9,
              request.json['amount']! as String,
              'pending',
            ),
          });
        });
        var made = 0;
        final bloc = rig.withdrawBloc(newKey: () => 'key-${++made}');
        addTearDown(bloc.close);
        await ready(bloc);

        final lost = bloc.stream.firstWhere((s) => s is WithdrawFailed);
        bloc.add(const WithdrawSubmitted('500.00'));
        final failed = await lost as WithdrawFailed;
        expect(failed.failure.isConnectionFailure, isTrue);

        final done = bloc.stream.firstWhere((s) => s is WithdrawSucceeded);
        bloc.add(const WithdrawSubmitted('500.00'));
        final success = await done as WithdrawSucceeded;
        expect(success.record.id, 9);
        expect(keys(), ['key-1', 'key-1']);
        expect(made, 1);
        expect(rig.adapter.sent('POST', '/host/withdrawals').last.json, {
          'amount': '500.00',
          'payout_account_id': 3,
          'idempotency_key': 'key-1',
        });

        // A new request (another amount) starts with a new key.
        await ready(bloc);
        final next = bloc.stream.firstWhere((s) => s is WithdrawSucceeded);
        bloc.add(const WithdrawSubmitted('600'));
        await next;
        expect(keys(), ['key-1', 'key-1', 'key-2']);
      },
    );

    test(
      'an answer from the server settles the request: the retry gets a new key',
      () async {
        stubHostEarnings(rig.adapter);
        var attempts = 0;
        rig.adapter.on('POST', '/host/withdrawals', (_) {
          attempts++;
          return attempts == 1
              ? FakeResponse.json(422, {
                  'message': 'Invalid.',
                  'errors': {
                    'amount': ['Below the minimum.'],
                  },
                })
              : FakeResponse.json(201, {
                  'data': withdrawalJson(9, '500', 'pending'),
                });
        });
        var made = 0;
        final bloc = rig.withdrawBloc(newKey: () => 'key-${++made}');
        addTearDown(bloc.close);
        await ready(bloc);

        final refused = bloc.stream.firstWhere((s) => s is WithdrawFailed);
        bloc.add(const WithdrawSubmitted('500'));
        final failed = await refused as WithdrawFailed;
        expect(failed.failure.fieldError('amount'), 'Below the minimum.');
        final done = bloc.stream.firstWhere((s) => s is WithdrawSucceeded);
        bloc.add(const WithdrawSubmitted('500'));
        await done;
        expect(keys(), ['key-1', 'key-2']);
      },
    );

    test('blocked withdrawals send nothing', () async {
      stubHostEarnings(
        rig.adapter,
        eligible: false,
        payout: payoutJson(status: 'pending'),
      );
      final bloc = rig.withdrawBloc();
      addTearDown(bloc.close);
      final loaded = bloc.stream.firstWhere((s) => s is WithdrawReady);
      bloc.add(const WithdrawStarted());
      final state = await loaded as WithdrawReady;
      expect(state.canSubmit, isFalse);
      expect(state.eligibility.blockingReasons, ['Payout account verified']);
      expect(state.payout?.verified, isFalse);
      // The submit is refused and no state follows: a read after it proves
      // the earlier event was handled.
      bloc.add(const WithdrawSubmitted('500'));
      final reloaded = bloc.stream.firstWhere((s) => s is WithdrawReady);
      bloc.add(const WithdrawRetried());
      await reloaded;
      expect(rig.adapter.sent('POST', '/host/withdrawals'), isEmpty);
    });

    test('a malformed amount is refused before anything is sent', () async {
      stubHostEarnings(rig.adapter);
      final bloc = rig.withdrawBloc();
      addTearDown(bloc.close);
      await ready(bloc);
      final refused = bloc.stream.firstWhere(
        (s) => s is WithdrawReady && s.amountIssue != null,
      );
      bloc.add(const WithdrawSubmitted('abc'));
      await refused;
      expect(rig.adapter.sent('POST', '/host/withdrawals'), isEmpty);
    });
  });

  group('PayoutAccountBloc', () {
    test('saving a payout account shows server field errors', () async {
      stubHostEarnings(rig.adapter, noPayout: true);
      rig.adapter.reply('POST', '/host/payout-account', 422, {
        'message': 'Invalid.',
        'errors': {
          'ifsc_code': ['The ifsc code format is invalid.'],
        },
      });
      final bloc = rig.payoutAccountBloc();
      addTearDown(bloc.close);
      final loaded = bloc.stream.firstWhere((s) => s is PayoutAccountReady);
      bloc.add(const PayoutAccountStarted());
      expect((await loaded as PayoutAccountReady).account, isNull);

      final refused = bloc.stream.firstWhere(
        (s) => s is PayoutAccountSaveFailed,
      );
      bloc.add(
        const PayoutAccountSubmitted(
          holderName: ' Asha Rao ',
          bankName: 'HDFC',
          accountNumber: '123456789012',
          ifsc: 'bad',
        ),
      );
      final failed = await refused as PayoutAccountSaveFailed;
      expect(
        failed.failure.fieldError('ifsc_code'),
        'The ifsc code format is invalid.',
      );
      expect(failed.account, isNull);
      // The domain trims the text and the IFSC goes up in capitals.
      expect(rig.adapter.sent('POST', '/host/payout-account').single.json, {
        'account_holder_name': 'Asha Rao',
        'bank_name': 'HDFC',
        'account_number': '123456789012',
        'ifsc_code': 'BAD',
      });
    });

    test('a saved account comes back masked and unverified', () async {
      stubHostEarnings(rig.adapter, noPayout: true);
      rig.adapter.reply('POST', '/host/payout-account', 201, {
        'data': {'payout_account': payoutJson(status: 'pending')},
      });
      final bloc = rig.payoutAccountBloc();
      addTearDown(bloc.close);
      final loaded = bloc.stream.firstWhere((s) => s is PayoutAccountReady);
      bloc.add(const PayoutAccountStarted());
      await loaded;
      final saved = bloc.stream.firstWhere((s) => s is PayoutAccountSaved);
      bloc.add(
        const PayoutAccountSubmitted(
          holderName: 'Asha Rao',
          bankName: 'HDFC',
          accountNumber: '123456789012',
          ifsc: 'HDFC0001234',
        ),
      );
      final state = await saved as PayoutAccountSaved;
      expect(state.account.maskedNumber, '••••1234');
      expect(state.account.verified, isFalse);
    });
  });
}
