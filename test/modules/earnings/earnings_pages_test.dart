// Port of the EarningsScreen scenarios of test/earnings_test.dart (commit
// 3b4607a) to EarningsPage, WithdrawPage and PayoutAccountPage. The old
// withdrawal sheet and payout sheet are now the two routed pages.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/shared/widgets/gradient_button.dart';
import 'package:luvzy_app/modules/earnings/earnings/presentation/bloc/earnings_event.dart';
import 'package:luvzy_app/modules/earnings/earnings/presentation/pages/earnings_page.dart';
import 'package:luvzy_app/modules/earnings/payout_account/presentation/bloc/payout_account_bloc.dart';
import 'package:luvzy_app/modules/earnings/payout_account/presentation/bloc/payout_account_event.dart';
import 'package:luvzy_app/modules/earnings/payout_account/presentation/pages/payout_account_page.dart';
import 'package:luvzy_app/modules/earnings/earnings/presentation/bloc/earnings_bloc.dart';
import 'package:luvzy_app/modules/earnings/withdraw/presentation/bloc/withdraw_bloc.dart';
import 'package:luvzy_app/modules/earnings/withdraw/presentation/bloc/withdraw_event.dart';
import 'package:luvzy_app/modules/earnings/withdraw/presentation/pages/withdraw_page.dart';

import '../../fakes/earnings/earnings_kit.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/field_error_finders.dart';
import '../../helpers/pump_app.dart';

void main() {
  final en = appText;
  late EarningsRig rig;

  setUp(() => rig = EarningsRig(ModuleTestKit()));
  tearDown(() => rig.kit.dispose());

  Future<GoRouter> pump(
    WidgetTester tester, {
    String initial = AppRoutes.earnings,
  }) async {
    useTallScreen(tester);
    // The lists build lazily now: a taller screen builds the whole page.
    tester.view.physicalSize = const Size(1080, 6000);
    return pumpRouted(
      tester,
      mediaAuth: testMediaAuth(),
      initial: initial,
      routes: [
        GoRoute(
          path: AppRoutes.earnings,
          builder: (context, state) => BlocProvider<EarningsBloc>(
            create: (_) => rig.earningsBloc()..add(const EarningsStarted()),
            child: const EarningsPage(),
          ),
        ),
        GoRoute(
          path: AppRoutes.withdraw,
          builder: (context, state) => BlocProvider<WithdrawBloc>(
            create: (_) => rig.withdrawBloc()..add(const WithdrawStarted()),
            child: const WithdrawPage(),
          ),
        ),
        stubRoute(AppRoutes.ratings, 'ratings-stub'),
        GoRoute(
          path: AppRoutes.payoutAccount,
          builder: (context, state) => BlocProvider<PayoutAccountBloc>(
            create: (_) =>
                rig.payoutAccountBloc()..add(const PayoutAccountStarted()),
            child: const PayoutAccountPage(),
          ),
        ),
      ],
    );
  }

  /// The opacity that dims a [GradientButton] with no action.
  double buttonOpacity(WidgetTester tester, String label) => tester
      .widget<AnimatedOpacity>(
        find
            .descendant(
              of: find.ancestor(
                of: find.text(label),
                matching: find.byType(GradientButton),
              ),
              matching: find.byType(AnimatedOpacity),
            )
            .first,
      )
      .opacity;

  /// Opens the Withdrawals tab (its first page loads then).
  Future<void> openWithdrawalsTab(WidgetTester tester) async {
    await tester.ensureVisible(find.text(en.earningsWithdrawalsHeading));
    await tester.tap(find.text(en.earningsWithdrawalsHeading));
    await tester.pumpAndSettle();
  }

  group('EarningsPage', () {
    testWidgets(
      'renders server earnings, activity, payout account and withdrawals',
      (tester) async {
        stubHostEarnings(rig.adapter);
        await pump(tester);
        expect(find.text('₹1,240.50'), findsOneWidget);
        expect(find.text('Lifetime ₹5,000 · Withdrawn ₹3,000'), findsOneWidget);
        expect(find.text(en.earningsSummaryHeading), findsOneWidget);
        expect(find.text('₹120'), findsOneWidget);
        expect(find.text('+20%'), findsOneWidget);
        expect(find.text('-20%'), findsOneWidget);
        expect(
          find.text('Total earnings in this period: ₹640'),
          findsOneWidget,
        );
        // The day is formatted in the page's language ("Nov 14"), not the server label.
        expect(find.text('Nov 14'), findsOneWidget);
        expect(
          find.text('₹1.5K'),
          findsOneWidget,
        ); // the axis top: the best day
        expect(find.text(en.earningsActivityTypeVideo), findsOneWidget);
        expect(find.text('+₹12.50'), findsNWidgets(2));
        expect(find.text('HDFC ••••1234'), findsOneWidget);
        expect(find.text(en.earningsPayoutVerified), findsOneWidget);
        expect(find.text('₹500 · HDFC ••••1234'), findsNothing);
        await openWithdrawalsTab(tester);
        expect(find.text('₹500 · HDFC ••••1234'), findsOneWidget);
        expect(find.text('Name mismatch'), findsOneWidget);
        // An unknown server status is shown as sent.
        expect(find.text('Under review'), findsOneWidget);
        expect(find.textContaining('sample'), findsNothing);
        expect(find.textContaining('demo'), findsNothing);
        expect(find.textContaining('fictional'), findsNothing);
        // Eligible with a payout account: the withdraw button is live.
        expect(buttonOpacity(tester, en.earningsBalanceRequestWithdrawal), 1);
      },
    );

    testWidgets('a host reaches her ratings from the page', (tester) async {
      stubHostEarnings(rig.adapter);
      await pump(tester);
      final link = find.byKey(const ValueKey('earnings-ratings-link'));
      await tester.ensureVisible(link);
      await tester.tap(link);
      await tester.pumpAndSettle();
      expect(find.text('ratings-stub'), findsOneWidget);
    });

    testWidgets('shows the non-host state on 403', (tester) async {
      rig.adapter.reply('GET', '/host/earnings/overview', 403, {
        'message': 'You are not allowed to do that.',
      });
      await pump(tester);
      expect(find.text(en.earningsHostsOnlyTitle), findsOneWidget);
      expect(find.text(en.earningsBalanceRequestWithdrawal), findsNothing);
      expect(find.text(en.commonActionRetry), findsNothing);
      expect(find.byKey(const ValueKey('earnings-ratings-link')), findsNothing);
    });

    testWidgets('shows an error state with retry', (tester) async {
      rig.adapter.reply('GET', '/host/earnings/overview', 500, {
        'message': 'Boom.',
      });
      await pump(tester);
      expect(find.text(en.earningsUnavailableTitle), findsOneWidget);
      expect(find.text('Boom.'), findsOneWidget);
      expect(find.text(en.commonActionRetry), findsOneWidget);

      stubHostEarnings(rig.adapter);
      await tester.tap(find.text(en.commonActionRetry));
      await tester.pumpAndSettle();
      expect(find.text(en.earningsUnavailableTitle), findsNothing);
      expect(find.text('₹1,240.50'), findsOneWidget);
      expect(rig.adapter.sent('GET', '/host/earnings/overview'), hasLength(2));
    });

    testWidgets(
      'the amount is at least the minimum and at most the available balance',
      (tester) async {
        stubHostEarnings(rig.adapter);
        await pump(tester, initial: AppRoutes.withdraw);
        // Only the minimum is named: there is no other maximum.
        expect(find.text('Amount in ₹ · minimum ₹500'), findsOneWidget);
        expect(find.textContaining('max'), findsNothing);

        await tester.enterText(find.byType(TextField), '499.99');
        await tester.tap(find.text(en.earningsWithdrawSheetSubmit));
        await tester.pump();
        expect(find.text('The minimum withdrawal is ₹500.'), findsOneWidget);

        await tester.enterText(find.byType(TextField), '1240.51');
        await tester.tap(find.text(en.earningsWithdrawSheetSubmit));
        await tester.pump();
        expect(
          find.text(
            'You can withdraw up to your available balance of ₹1,240.50.',
          ),
          findsOneWidget,
        );
        expect(rig.adapter.sent('POST', '/host/withdrawals'), isEmpty);

        // The whole balance is allowed.
        rig.adapter.reply('POST', '/host/withdrawals', 201, {
          'data': withdrawalJson(9, '1240.50', 'pending'),
        });
        await tester.enterText(find.byType(TextField), '1240.50');
        await tester.tap(find.text(en.earningsWithdrawSheetSubmit));
        await tester.pumpAndSettle();
        expect(
          rig.adapter.sent('POST', '/host/withdrawals').single.json['amount'],
          '1240.50',
        );
        await settleToasts(tester);
      },
    );

    testWidgets('blocked withdrawals explain why and disable the button', (
      tester,
    ) async {
      stubHostEarnings(
        rig.adapter,
        eligible: false,
        payout: payoutJson(status: 'pending'),
      );
      await pump(tester);
      expect(find.text('Payout account verified'), findsOneWidget);
      expect(find.text(en.earningsPayoutPending), findsOneWidget);
      expect(buttonOpacity(tester, en.earningsBalanceRequestWithdrawal), .5);
      await tester.ensureVisible(
        find.text(en.earningsBalanceRequestWithdrawal),
      );
      await tester.tap(find.text(en.earningsBalanceRequestWithdrawal));
      await tester.pumpAndSettle();
      expect(find.text(en.earningsWithdrawSheetTitle), findsNothing);
    });

    testWidgets('no payout account keeps the withdraw button disabled', (
      tester,
    ) async {
      stubHostEarnings(rig.adapter, noPayout: true);
      await pump(tester);
      expect(find.text(en.earningsPayoutEmptyTitle), findsOneWidget);
      expect(buttonOpacity(tester, en.earningsBalanceRequestWithdrawal), .5);
    });

    testWidgets('loads more activity on its own, with no Load more button', (
      tester,
    ) async {
      stubHostEarnings(rig.adapter);
      await pump(tester);
      // The tall screen reaches the bottom zone, so page 2 follows page 1.
      expect(find.text('Load more'), findsNothing);
      expect(find.text(en.earningsActivityTypeVideo), findsOneWidget);
      expect(find.text(en.earningsActivityTypeChat), findsOneWidget);
    });
  });

  group('EarningsPage chart', () {
    testWidgets('shows only the last 7 days, with no period tabs', (
      tester,
    ) async {
      stubHostEarnings(rig.adapter);
      await pump(tester);
      expect(find.text(en.earningsChartOverviewTitle), findsOneWidget);
      expect(find.text(en.earningsChartPeriodWeek), findsOneWidget);
      expect(
        rig.adapter
            .sent('GET', '/host/earnings/chart')
            .single
            .uri
            .queryParameters['period'],
        '7d',
      );
      expect(find.text(en.earningsChartPeriod30Days), findsNothing);
      expect(find.byKey(const ValueKey('earnings-period-30d')), findsNothing);
    });
  });

  group('WithdrawPage', () {
    testWidgets('requests a withdrawal from the withdraw page', (tester) async {
      stubHostEarnings(rig.adapter);
      rig.adapter.reply('POST', '/host/withdrawals', 201, {
        'data': withdrawalJson(9, '500.50', 'pending'),
      });
      await pump(tester);
      await openWithdrawalsTab(tester);
      expect(find.text('₹500 · HDFC ••••1234'), findsOneWidget);
      expect(find.text('₹500.50 · HDFC ••••1234'), findsNothing);

      await tester.ensureVisible(
        find.text(en.earningsBalanceRequestWithdrawal),
      );
      await tester.tap(find.text(en.earningsBalanceRequestWithdrawal));
      await tester.pumpAndSettle();
      expect(find.text(en.earningsWithdrawSheetTitle), findsWidgets);
      expect(find.text('HDFC ••••1234'), findsNothing);
      expect(
        find.textContaining('HDFC ••••1234'),
        findsOneWidget,
        reason: 'the "paid to" line names the account',
      );

      // The field takes digits and dots only: letters leave it empty.
      await tester.enterText(find.byType(TextField), 'abc');
      await tester.tap(find.text(en.earningsWithdrawSheetSubmit));
      await tester.pump();
      expect(find.text(en.earningsWithdrawSheetAmountInvalid), findsOneWidget);
      expect(rig.adapter.sent('POST', '/host/withdrawals'), isEmpty);

      // The server now lists the new withdrawal.
      rig.adapter.reply('GET', '/host/withdrawals', 200, {
        'data': {
          'data': [withdrawalJson(9, '500.50', 'pending')],
          'current_page': 1,
          'last_page': 1,
        },
      });
      await tester.enterText(find.byType(TextField), '500.50');
      await tester.tap(find.text(en.earningsWithdrawSheetSubmit));
      await tester.pumpAndSettle();
      final body = rig.adapter.sent('POST', '/host/withdrawals').single.json;
      expect(body['amount'], '500.50');
      expect(body['payout_account_id'], 3);
      expect(
        (body['idempotency_key'] as String).length,
        greaterThanOrEqualTo(16),
      );
      // Back on the earnings page, which reloaded.
      expect(find.text(en.earningsWithdrawalsRequested), findsOneWidget);
      expect(find.text(en.earningsWithdrawSheetTitle), findsNothing);
      expect(find.text('₹500.50 · HDFC ••••1234'), findsOneWidget);
      expect(rig.adapter.sent('GET', '/host/earnings/overview'), hasLength(2));
      await settleToasts(tester);
    });

    testWidgets(
      'a refused withdrawal shows the server message under the amount',
      (tester) async {
        stubHostEarnings(rig.adapter);
        rig.adapter.reply('POST', '/host/withdrawals', 422, {
          'message': 'Invalid.',
          'errors': {
            'amount': ['Withdrawals are paused right now.'],
          },
        });
        await pump(tester, initial: AppRoutes.withdraw);
        await tester.enterText(find.byType(TextField), '600');
        await tester.tap(find.text(en.earningsWithdrawSheetSubmit));
        await tester.pumpAndSettle();
        expect(find.text('Withdrawals are paused right now.'), findsOneWidget);
        expect(rig.adapter.sent('POST', '/host/withdrawals'), hasLength(1));
      },
    );

    testWidgets('editing the amount clears its message at once', (
      tester,
    ) async {
      stubHostEarnings(rig.adapter);
      rig.adapter.reply('POST', '/host/withdrawals', 422, {
        'message': 'Invalid.',
        'errors': {
          'amount': ['Withdrawals are paused right now.'],
        },
      });
      await pump(tester, initial: AppRoutes.withdraw);
      final amount = find.byType(TextField);
      // The form's own check.
      await tester.enterText(amount, 'abc');
      await tester.tap(find.text(en.earningsWithdrawSheetSubmit));
      await tester.pump();
      expect(find.text(en.earningsWithdrawSheetAmountInvalid), findsOneWidget);
      await tester.enterText(amount, '6');
      await tester.pump();
      expect(find.text(en.earningsWithdrawSheetAmountInvalid), findsNothing);
      expect(fieldErrorText(tester, amount), isNull);
      // The same refusal again shows again, then the next edit clears it.
      await tester.enterText(amount, 'abc');
      await tester.tap(find.text(en.earningsWithdrawSheetSubmit));
      await tester.pump();
      expect(find.text(en.earningsWithdrawSheetAmountInvalid), findsOneWidget);
      // The server's message.
      await tester.enterText(amount, '600');
      await tester.tap(find.text(en.earningsWithdrawSheetSubmit));
      await tester.pumpAndSettle();
      expect(find.text('Withdrawals are paused right now.'), findsOneWidget);
      await tester.enterText(amount, '601');
      await tester.pump();
      expect(find.text('Withdrawals are paused right now.'), findsNothing);
      expect(fieldErrorText(tester, amount), isNull);
    });

    testWidgets('blocked withdrawals explain why and disable the button', (
      tester,
    ) async {
      stubHostEarnings(
        rig.adapter,
        eligible: false,
        payout: payoutJson(status: 'pending'),
      );
      await pump(tester, initial: AppRoutes.withdraw);
      expect(find.text('Payout account verified'), findsOneWidget);
      expect(buttonOpacity(tester, en.earningsWithdrawSheetSubmit), .5);
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
      await tester.tap(find.text(en.earningsWithdrawSheetSubmit));
      await tester.pumpAndSettle();
      expect(rig.adapter.sent('POST', '/host/withdrawals'), isEmpty);
    });

    testWidgets('shows an error state with retry when it cannot load', (
      tester,
    ) async {
      stubHostEarnings(rig.adapter);
      rig.adapter.reply('GET', '/host/withdrawals/eligibility', 500, {
        'message': 'Boom.',
      });
      await pump(tester, initial: AppRoutes.withdraw);
      expect(find.text('Boom.'), findsOneWidget);
      rig.adapter.reply('GET', '/host/withdrawals/eligibility', 200, {
        'data': {
          'is_eligible': true,
          'minimum_withdrawal': '500.00',
          'maximum_withdrawal': '1240.50',
          'withdrawable_balance': '1240.50',
          'checks': [],
          'blocking_reasons': [],
        },
      });
      await tester.tap(find.text(en.commonActionRetry));
      await tester.pumpAndSettle();
      expect(find.text('Boom.'), findsNothing);
      expect(buttonOpacity(tester, en.earningsWithdrawSheetSubmit), 1);
    });
  });

  group('PayoutAccountPage', () {
    testWidgets('saving a payout account shows server field errors', (
      tester,
    ) async {
      stubHostEarnings(rig.adapter, noPayout: true);
      rig.adapter.reply('POST', '/host/payout-account', 422, {
        'message': 'Invalid.',
        'errors': {
          'ifsc_code': ['The ifsc code format is invalid.'],
        },
      });
      await pump(tester);
      expect(find.text(en.earningsPayoutEmptyTitle), findsOneWidget);
      await tester.ensureVisible(find.text(en.earningsPayoutAdd));
      await tester.tap(find.text(en.earningsPayoutAdd));
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      expect(fields, findsNWidgets(4));
      await tester.enterText(fields.at(0), 'Asha Rao');
      await tester.enterText(fields.at(1), 'HDFC');
      await tester.enterText(fields.at(2), '123456789012');
      await tester.enterText(fields.at(3), 'bad');
      await tester.tap(find.text(en.earningsPayoutSheetSubmit));
      await tester.pumpAndSettle();
      expect(find.text('The ifsc code format is invalid.'), findsOneWidget);
      expect(
        rig.adapter
            .sent('POST', '/host/payout-account')
            .single
            .json['ifsc_code'],
        'BAD',
      );
    });

    testWidgets('the eye button shows and hides the account number', (
      tester,
    ) async {
      stubHostEarnings(rig.adapter, noPayout: true);
      await pump(tester);
      await tester.ensureVisible(find.text(en.earningsPayoutAdd));
      await tester.tap(find.text(en.earningsPayoutAdd));
      await tester.pumpAndSettle();
      final number = find.byType(TextField).at(2);
      bool obscured() => tester.widget<TextField>(number).obscureText;
      await tester.enterText(number, '123456789012');
      expect(obscured(), isTrue);
      expect(find.byTooltip(en.earningsPayoutShowNumber), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('payout-number-visibility')));
      await tester.pump();
      expect(obscured(), isFalse);
      expect(find.byTooltip(en.earningsPayoutHideNumber), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('payout-number-visibility')));
      await tester.pump();
      expect(obscured(), isTrue);
    });

    testWidgets('editing a field clears only that field message', (
      tester,
    ) async {
      stubHostEarnings(rig.adapter, noPayout: true);
      rig.adapter.reply('POST', '/host/payout-account', 422, {
        'message': 'Invalid.',
        'errors': {
          'bank_name': ['Bank not supported.'],
          'ifsc_code': ['The ifsc code format is invalid.'],
        },
      });
      await pump(tester);
      await tester.ensureVisible(find.text(en.earningsPayoutAdd));
      await tester.tap(find.text(en.earningsPayoutAdd));
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Asha Rao');
      await tester.enterText(fields.at(1), 'HDFC');
      await tester.enterText(fields.at(2), '123456789012');
      await tester.enterText(fields.at(3), 'bad');
      await tester.tap(find.text(en.earningsPayoutSheetSubmit));
      await tester.pumpAndSettle();
      expect(find.text('Bank not supported.'), findsOneWidget);
      expect(find.text('The ifsc code format is invalid.'), findsOneWidget);

      await tester.enterText(fields.at(3), 'badx');
      await tester.pump();
      expect(find.text('The ifsc code format is invalid.'), findsNothing);
      expect(fieldErrorText(tester, fields.at(3)), isNull);
      expect(find.text('Bank not supported.'), findsOneWidget);
      expect(fieldErrorText(tester, fields.at(1)), isNotNull);

      await tester.enterText(fields.at(1), 'HDFC Bank');
      await tester.pump();
      expect(find.text('Bank not supported.'), findsNothing);
      expect(fieldErrorText(tester, fields.at(1)), isNull);
    });

    testWidgets('a saved account returns to the earnings page, masked', (
      tester,
    ) async {
      stubHostEarnings(rig.adapter, noPayout: true);
      rig.adapter.reply('POST', '/host/payout-account', 201, {
        'data': {'payout_account': payoutJson(status: 'pending')},
      });
      await pump(tester);
      await tester.ensureVisible(find.text(en.earningsPayoutAdd));
      await tester.tap(find.text(en.earningsPayoutAdd));
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Asha Rao');
      await tester.enterText(fields.at(1), 'HDFC');
      await tester.enterText(fields.at(2), '123456789012');
      await tester.enterText(fields.at(3), 'HDFC0001234');
      // The server now has the account.
      rig.adapter.reply('GET', '/host/payout-account', 200, {
        'data': {'payout_account': payoutJson(status: 'pending')},
      });
      await tester.tap(find.text(en.earningsPayoutSheetSubmit));
      await tester.pumpAndSettle();
      expect(find.text(en.earningsPayoutSaved), findsOneWidget);
      expect(find.text('HDFC ••••1234'), findsOneWidget);
      expect(find.text(en.earningsPayoutPending), findsOneWidget);
      expect(find.textContaining('123456789012'), findsNothing);
      await settleToasts(tester);
    });
  });

  group('pending earnings and paid or failed withdrawals', () {
    void stubPending() {
      stubHostEarnings(rig.adapter);
      rig.adapter
        ..reply('GET', '/host/earnings/overview', 200, {
          'data': {
            'withdrawable_balance': '1240.50',
            'pending_earnings': '310.25',
            'pending_next_release_at': '2026-12-20T10:00:00+05:30',
            'earnings_hold_days': 7,
            'lifetime_earnings': '5000.00',
            'total_withdrawn': '3000.00',
            'earnings_data_available': true,
            'withdrawal': {'minimum_amount': '500.00', 'is_eligible': true},
          },
        })
        ..reply('GET', '/host/withdrawals/eligibility', 200, {
          'data': {
            'is_eligible': true,
            'minimum_withdrawal': '500.00',
            'maximum_withdrawal': '1240.50',
            'withdrawable_balance': '1240.50',
            'pending_balance': '310.25',
            'pending_next_release_at': '2026-12-20T10:00:00+05:30',
            'earnings_hold_days': 7,
            'checks': <Object?>[],
            'blocking_reasons': <Object?>[],
          },
        });
    }

    testWidgets('the earnings page shows pending apart from available', (
      tester,
    ) async {
      stubPending();
      await pump(tester);
      expect(find.text('₹1,240.50'), findsWidgets);
      final line = tester.widget<Text>(
        find.byKey(const ValueKey('pending-earnings')),
      );
      expect(line.data, startsWith('₹310.25 pending · available from '));
      expect(line.data, contains('2026'));
      expect(
        find.text('New earnings become withdrawable after 7 days'),
        findsOneWidget,
      );
    });

    testWidgets('the withdraw page shows the same pending note', (
      tester,
    ) async {
      stubPending();
      await pump(tester, initial: AppRoutes.withdraw);
      expect(find.byKey(const ValueKey('pending-earnings')), findsOneWidget);
      expect(
        find.text('New earnings become withdrawable after 7 days'),
        findsOneWidget,
      );
    });

    testWidgets('nothing pending and no hold shows no note', (tester) async {
      stubHostEarnings(rig.adapter);
      await pump(tester);
      expect(find.byKey(const ValueKey('pending-earnings')), findsNothing);
      expect(find.byKey(const ValueKey('earnings-hold-note')), findsNothing);
    });

    testWidgets('a paid withdrawal shows Paid with its reference, a failed '
        'one says the funds returned', (tester) async {
      stubHostEarnings(rig.adapter);
      rig.adapter.reply('GET', '/host/withdrawals', 200, {
        'data': {
          'data': [
            {
              ...withdrawalJson(3, '500.00', 'completed'),
              'completed_at': '2026-11-20T10:00:00+05:30',
              'settlement_reference': 'UTR123456',
            },
            withdrawalJson(4, '700.00', 'failed'),
          ],
          'current_page': 1,
          'last_page': 1,
        },
      });
      await pump(tester);
      await openWithdrawalsTab(tester);
      expect(find.text('Paid'), findsOneWidget);
      expect(find.text('Reference UTR123456'), findsOneWidget);
      expect(find.text('Payout failed'), findsOneWidget);
      expect(
        find.text('Payout failed — funds returned to your balance'),
        findsOneWidget,
      );
    });

    test('the models read the new fields', () async {
      stubPending();
      final overview = await rig.repository.overview();
      expect(overview.pendingEarnings, '310.25');
      expect(overview.earningsHoldDays, 7);
      expect(overview.pendingNextReleaseAt, isNotNull);
      final eligibility = await rig.repository.eligibility();
      expect(eligibility.pendingBalance, '310.25');
      expect(eligibility.earningsHoldDays, 7);
    });
  });
}
