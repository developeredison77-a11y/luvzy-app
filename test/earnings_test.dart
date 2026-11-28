import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/network/customer_api.dart';
import 'package:luvzy_app/features/wallet/data/earnings_models.dart';
import 'package:luvzy_app/features/wallet/data/earnings_repository.dart';
import 'package:luvzy_app/features/wallet/presentation/screens/earnings_screen.dart';
import 'package:luvzy_app/features/wallet/presentation/state/earnings_providers.dart';

import 'support/fakes.dart';
import 'support/harness.dart';

Map<String, Object?> _payout({String status = 'verified'}) => {
  'id': 3,
  'bank_name': 'HDFC',
  'account_holder_name': 'Asha Rao',
  'masked_account_number': '••••1234',
  'ifsc_code': 'HDFC0001234',
  'verification_status': status,
  'verified_at': null,
};

Map<String, Object?> _withdrawal(int id, String amount, String status) => {
  'id': id,
  'reference': 'WD-$id',
  'amount': amount,
  'currency': 'INR',
  'status': status,
  'requested_at': '2026-11-18T10:00:00+05:30',
  'processed_at': null,
  'completed_at': null,
  'settlement_reference': null,
  'payout_method': {'bank_name': 'HDFC', 'masked_account_number': '••••1234'},
  'rejection_reason': status == 'rejected' ? 'Name mismatch' : null,
};

FakeTransport _hostTransport({
  bool eligible = true,
  Map<String, Object?>? payout,
  int transactionPages = 2,
}) {
  final transport = FakeTransport()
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
            'passed': payout != null,
          },
        ],
        'blocking_reasons': eligible ? [] : ['Payout account verified'],
      },
    })
    ..reply('GET', '/host/payout-account', 200, {
      'data': {'payout_account': payout ?? _payout()},
    })
    ..on('GET', '/host/earnings/transactions', (request) {
      final page = int.parse(request.uri.queryParameters['page'] ?? '1');
      return jsonResponse(200, {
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
          _withdrawal(2, '500.00', 'under_review'),
          _withdrawal(1, '300.50', 'rejected'),
        ],
        'current_page': 1,
        'last_page': 1,
      },
    });
  return transport;
}

void main() {
  test('rupee formatting handles whole, fractional, negative and missing', () {
    expect(formatRupees('1240.50'), '₹1,240.50');
    expect(formatRupees('5000.00'), '₹5,000');
    expect(formatRupees(12.5), '₹12.50');
    expect(formatRupees(-12.5), '-₹12.50');
    expect(formatRupees(null), '—');
    expect(formatRupees('abc'), '—');
  });

  group('EarningsRepository', () {
    test('parses overview, statistics, chart and eligibility', () async {
      final repository = EarningsRepository(testApi(_hostTransport()));
      final overview = await repository.overview();
      expect(overview.withdrawableBalance, '1240.50');
      expect(overview.minimumWithdrawal, '500.00');
      expect(overview.canWithdraw, isTrue);
      final stats = await repository.statistics();
      expect(stats.today.growth, 20);
      expect(stats.thisWeek.growth, -20);
      expect(stats.thisMonth.growth, isNull);
      final chart = await repository.chart();
      expect(chart.total, '640.00');
      expect(chart.points.map((p) => p.amount), [0, 1500, 250]);
      final eligibility = await repository.eligibility();
      expect(eligibility.eligible, isTrue);
      expect(eligibility.checks.single.key, 'payout_account');
    });

    test('parses nested paginators and the payout account', () async {
      final repository = EarningsRepository(testApi(_hostTransport()));
      final transactions = await repository.transactions();
      expect(transactions.hasMore, isTrue);
      expect(transactions.items.single.rupees, 12.5);
      expect(transactions.items.single.type, 'video');
      final withdrawals = await repository.withdrawals();
      expect(withdrawals.items.first.status, 'under_review');
      expect(withdrawals.items.last.rejectionReason, 'Name mismatch');
      final account = await repository.payoutAccount();
      expect(account?.maskedNumber, '••••1234');
      expect(account?.verified, isTrue);
    });

    test('no payout account yields null', () async {
      final transport = FakeTransport()
        ..reply('GET', '/host/payout-account', 200, {
          'data': {'payout_account': null},
        });
      expect(
        await EarningsRepository(testApi(transport)).payoutAccount(),
        isNull,
      );
    });

    test(
      'saves a payout account and creates a withdrawal with the right bodies',
      () async {
        final transport = FakeTransport()
          ..reply('POST', '/host/payout-account', 201, {
            'data': {'payout_account': _payout(status: 'pending')},
          })
          ..reply('POST', '/host/withdrawals', 201, {
            'data': _withdrawal(9, '500.00', 'pending'),
          });
        final repository = EarningsRepository(testApi(transport));
        final account = await repository.savePayoutAccount(
          holderName: 'Asha Rao',
          bankName: 'HDFC',
          accountNumber: '123456789012',
          ifsc: 'HDFC0001234',
        );
        expect(account.verified, isFalse);
        expect(
          transport.bodyOf(
            transport.sent('POST', '/host/payout-account').single,
          ),
          {
            'account_holder_name': 'Asha Rao',
            'bank_name': 'HDFC',
            'account_number': '123456789012',
            'ifsc_code': 'HDFC0001234',
          },
        );
        final record = await repository.createWithdrawal(
          amount: '500.00',
          payoutAccountId: 3,
          idempotencyKey: 'abcdefghijklmnop',
        );
        expect(record.reference, 'WD-9');
        expect(
          transport.bodyOf(transport.sent('POST', '/host/withdrawals').single),
          {
            'amount': '500.00',
            'payout_account_id': 3,
            'idempotency_key': 'abcdefghijklmnop',
          },
        );
      },
    );
  });

  group('EarningsNotifier', () {
    test('a non-host gets a 403 error', () async {
      final transport = FakeTransport()
        ..reply('GET', '/host/earnings/overview', 403, {
          'message': 'You are not allowed to do that.',
        });
      final container = testContainer(transport);
      addTearDown(container.dispose);
      final sub = container.listen(earningsProvider, (_, __) {});
      addTearDown(sub.close);
      await expectLater(
        container.read(earningsProvider.future),
        throwsA(
          isA<CustomerApiException>().having(
            (e) => e.statusCode,
            'status',
            403,
          ),
        ),
      );
    });

    test(
      'withdrawal retries reuse the key; a different amount gets a new one',
      () async {
        final transport = _hostTransport();
        final container = testContainer(transport);
        addTearDown(container.dispose);
        final sub = container.listen(earningsProvider, (_, __) {});
        addTearDown(sub.close);
        await container.read(earningsProvider.future);
        final notifier = container.read(earningsProvider.notifier);

        var attempts = 0;
        transport.on('POST', '/host/withdrawals', (request) {
          attempts++;
          if (attempts == 1) throw const SocketException('offline');
          return jsonResponse(201, {
            'data': _withdrawal(9, '500.00', 'pending'),
          });
        });
        await expectLater(
          notifier.requestWithdrawal(amount: '500.00', payoutAccountId: 3),
          throwsA(isA<CustomerApiException>()),
        );
        final record = await notifier.requestWithdrawal(
          amount: '500.00',
          payoutAccountId: 3,
        );
        final keys = transport
            .sent('POST', '/host/withdrawals')
            .map((r) => transport.bodyOf(r)['idempotency_key'])
            .toList();
        expect(keys[0], keys[1]);
        expect(record.id, 9);
        final withdrawals = container
            .read(earningsProvider)
            .value!
            .withdrawals
            .items;
        expect(withdrawals.first.id, 9);

        transport.reply('POST', '/host/withdrawals', 201, {
          'data': _withdrawal(10, '600.00', 'pending'),
        });
        await notifier.requestWithdrawal(amount: '600.00', payoutAccountId: 3);
        final latest = transport
            .sent('POST', '/host/withdrawals')
            .map((r) => transport.bodyOf(r)['idempotency_key'])
            .last;
        expect(latest, isNot(keys[0]));
      },
    );

    test('loads more transactions without losing the first page', () async {
      final container = testContainer(_hostTransport());
      addTearDown(container.dispose);
      final sub = container.listen(earningsProvider, (_, __) {});
      addTearDown(sub.close);
      await container.read(earningsProvider.future);
      await container.read(earningsProvider.notifier).loadMoreTransactions();
      final items = container.read(earningsProvider).value!.transactions.items;
      expect(items.map((t) => t.type), ['video', 'chat']);
    });
  });

  group('EarningsScreen', () {
    testWidgets(
      'renders server earnings, activity, payout account and withdrawals',
      (tester) async {
        ignoreTestFontOverflow();
        await pumpScreen(
          tester,
          const EarningsScreen(),
          _hostTransport(),
          profileType: 'girl',
        );
        expect(find.text('₹1,240.50'), findsOneWidget);
        expect(find.text('Lifetime ₹5,000 · Withdrawn ₹3,000'), findsOneWidget);
        expect(find.text('Earnings summary'), findsOneWidget);
        expect(find.text('₹120'), findsOneWidget);
        expect(find.text('+20%'), findsOneWidget);
        expect(find.text('-20%'), findsOneWidget);
        expect(find.text('Last 7 days · ₹640'), findsOneWidget);
        expect(find.text('14 Nov'), findsOneWidget);
        expect(find.text('1.5k'), findsOneWidget);
        expect(find.text('Video call'), findsOneWidget);
        expect(find.text('+₹12.50'), findsOneWidget);
        expect(find.text('HDFC ••••1234'), findsOneWidget);
        expect(find.text('Verified'), findsOneWidget);
        expect(find.text('₹500 · HDFC ••••1234'), findsOneWidget);
        expect(find.text('Name mismatch'), findsOneWidget);
        expect(find.textContaining('sample'), findsNothing);
        expect(find.textContaining('demo'), findsNothing);
        expect(find.textContaining('fictional'), findsNothing);
      },
    );

    testWidgets('shows the non-host state on 403', (tester) async {
      final transport = FakeTransport()
        ..reply('GET', '/host/earnings/overview', 403, {
          'message': 'You are not allowed to do that.',
        });
      await pumpScreen(tester, const EarningsScreen(), transport);
      expect(find.text('Earnings are for hosts'), findsOneWidget);
      expect(find.text('Request withdrawal'), findsNothing);
      expect(find.text('Retry'), findsNothing);
    });

    testWidgets('shows an error state with retry', (tester) async {
      final transport = FakeTransport()
        ..reply('GET', '/host/earnings/overview', 500, {'message': 'Boom.'});
      await pumpScreen(tester, const EarningsScreen(), transport);
      expect(find.text('Earnings unavailable'), findsOneWidget);
      expect(find.text('Boom.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('blocked withdrawals explain why and disable the button', (
      tester,
    ) async {
      ignoreTestFontOverflow();
      await pumpScreen(
        tester,
        const EarningsScreen(),
        _hostTransport(eligible: false, payout: _payout(status: 'pending')),
        profileType: 'girl',
      );
      expect(find.text('Payout account verified'), findsOneWidget);
      expect(find.text('Pending verification'), findsOneWidget);
      final button = tester.widget<Opacity>(
        find
            .ancestor(
              of: find.text('Request withdrawal'),
              matching: find.byType(Opacity),
            )
            .first,
      );
      expect(button.opacity, .5);
    });

    testWidgets('requests a withdrawal from the sheet', (tester) async {
      ignoreTestFontOverflow();
      final transport = _hostTransport()
        ..reply('POST', '/host/withdrawals', 201, {
          'data': _withdrawal(9, '500.50', 'pending'),
        });
      await pumpScreen(
        tester,
        const EarningsScreen(),
        transport,
        profileType: 'girl',
      );
      await tester.ensureVisible(find.text('Request withdrawal'));
      await tester.tap(find.text('Request withdrawal'));
      await tester.pumpAndSettle();
      expect(find.text('Request a withdrawal'), findsOneWidget);

      await tester.enterText(find.byType(TextField).last, 'abc');
      await tester.tap(find.text('Submit withdrawal request'));
      await tester.pump();
      expect(find.textContaining('Enter an amount in rupees'), findsOneWidget);
      expect(transport.sent('POST', '/host/withdrawals'), isEmpty);

      await tester.enterText(find.byType(TextField).last, '500.50');
      await tester.tap(find.text('Submit withdrawal request'));
      await tester.pumpAndSettle();
      final body = transport.bodyOf(
        transport.sent('POST', '/host/withdrawals').single,
      );
      expect(body['amount'], '500.50');
      expect(body['payout_account_id'], 3);
      expect(
        (body['idempotency_key'] as String).length,
        greaterThanOrEqualTo(16),
      );
      expect(find.text('Request a withdrawal'), findsNothing);
    });

    testWidgets('saving a payout account shows server field errors', (
      tester,
    ) async {
      ignoreTestFontOverflow();
      final transport = _hostTransport(payout: null)
        ..reply('GET', '/host/payout-account', 200, {
          'data': {'payout_account': null},
        })
        ..reply('POST', '/host/payout-account', 422, {
          'message': 'Invalid.',
          'errors': {
            'ifsc_code': ['The ifsc code format is invalid.'],
          },
        });
      await pumpScreen(
        tester,
        const EarningsScreen(),
        transport,
        profileType: 'girl',
      );
      expect(find.text('No payout account yet'), findsOneWidget);
      await tester.ensureVisible(find.text('Add payout account'));
      await tester.tap(find.text('Add payout account'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Asha Rao');
      await tester.enterText(fields.at(1), 'HDFC');
      await tester.enterText(fields.at(2), '123456789012');
      await tester.enterText(fields.at(3), 'bad');
      await tester.tap(find.text('Save payout account'));
      await tester.pumpAndSettle();
      expect(find.text('The ifsc code format is invalid.'), findsOneWidget);
      expect(
        transport.bodyOf(
          transport.sent('POST', '/host/payout-account').single,
        )['ifsc_code'],
        'BAD',
      );
    });
  });
}
