import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/network/customer_api.dart';
import 'package:luvzy_app/features/auth/presentation/screens/auth_screens.dart';
import 'package:luvzy_app/features/calls/data/call_models.dart';
import 'package:luvzy_app/features/calls/presentation/screens/calls_screen.dart';
import 'package:luvzy_app/features/calls/presentation/state/call_controller.dart';
import 'package:luvzy_app/features/profile/presentation/state/demo_controller.dart';
import 'package:luvzy_app/features/session/session_controller.dart';
import 'package:luvzy_app/features/wallet/data/alternative_billing.dart';
import 'package:luvzy_app/features/wallet/data/razorpay_gateway.dart';
import 'package:luvzy_app/features/wallet/presentation/screens/wallet_screens.dart';

import 'support/fakes.dart';

class _RingingCall extends ActiveCallController {
  @override
  ActiveCallState build() {
    super.build();
    return ActiveCallState(
      phase: CallPhase.ringing,
      call: CallPayload.fromJson({
        'id': 5,
        'type': 'video',
        'status': 'ringing',
        'direction': 'outgoing',
        'peer': {'id': 9, 'name': 'Ananya', 'age': 24},
        'rate_coins_per_minute': 40,
        'is_billable': true,
      }),
      balance: 560,
    );
  }
}

void main() {
  testWidgets(
    'wallet shows server balance, packs, history and starts Checkout',
    (tester) async {
      final transport = FakeTransport()
        ..reply('GET', '/wallet', 200, {
          'data': {
            'balance': 610,
            'payments': {
              'enabled': true,
              'provider': 'razorpay',
              'mode': 'test',
            },
          },
        })
        ..reply('GET', '/wallet/packages', 200, {
          'data': [
            {
              'id': 1,
              'code': 'STARTER',
              'name': 'Starter',
              'coins': 100,
              'bonus_coins': 10,
              'total_coins': 110,
              'price_minor': 2000,
              'currency': 'INR',
              'label': 'Popular',
            },
          ],
        })
        ..reply('GET', '/wallet/transactions', 200, {
          'data': [
            {
              'id': '55',
              'direction': 'credit',
              'coins': 110,
              'balance_after': 610,
              'type': 'purchase',
              'description': 'Coin purchase · Starter',
              'created_at': '2026-11-19T10:00:00+00:00',
            },
          ],
          'meta': {
            'current_page': 1,
            'last_page': 1,
            'per_page': 20,
            'total': 1,
          },
        })
        ..reply('POST', '/wallet/orders', 201, {
          'data': {
            'order': {'id': 12, 'status': 'created', 'coins': 110},
            'checkout': {
              'key': 'rzp_test_abc',
              'order_id': 'order_ABC',
              'amount': 2000,
              'currency': 'INR',
              'name': 'Luvzy',
              'description': 'Starter · 110 coins',
              'prefill': {},
              'notes': {},
            },
          },
        });
      final razorpay = FakeRazorpay();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            customerApiProvider.overrideWithValue(testApi(transport)),
            sessionControllerProvider.overrideWith(FixedSession.new),
            razorpayCheckoutEnabledProvider.overrideWithValue(true),
            alternativeBillingProvider.overrideWithValue(
              FakeAlternativeBilling(),
            ),
            razorpayGatewayProvider.overrideWithValue(razorpay),
          ],
          child: const MaterialApp(home: Scaffold(body: WalletScreen())),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('🪙 610'), findsOneWidget);
      expect(find.text('🪙 110 coins'), findsOneWidget);
      expect(find.text('100 + 10 bonus coins'), findsOneWidget);
      expect(find.text('₹20'), findsOneWidget);
      expect(find.text('POPULAR'), findsOneWidget);
      expect(find.text('Razorpay test mode'), findsOneWidget);
      expect(find.text('Coin purchase · Starter'), findsOneWidget);
      expect(find.text('+110'), findsOneWidget);
      expect(find.text('Preview low balance'), findsNothing);

      await tester.ensureVisible(find.text('Get coins'));
      await tester.tap(find.text('Get coins'));
      await tester.pumpAndSettle();
      expect(find.text('Confirm coin pack'), findsOneWidget);
      await tester.tap(find.text('Continue to payment'));
      await tester.pumpAndSettle();
      expect(razorpay.opened.single['order_id'], 'order_ABC');
      expect(razorpay.opened.single['key'], 'rzp_test_abc');
    },
  );

  testWidgets('wallet shows the unavailable state when payments are off', (
    tester,
  ) async {
    final transport = FakeTransport()
      ..reply('GET', '/wallet', 200, {
        'data': {
          'balance': 5,
          'payments': {'enabled': false, 'provider': null, 'mode': null},
        },
      })
      ..reply('GET', '/wallet/packages', 200, {'data': []})
      ..reply('GET', '/wallet/transactions', 200, {
        'data': [],
        'meta': {'current_page': 1, 'last_page': 1},
      });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customerApiProvider.overrideWithValue(testApi(transport)),
          sessionControllerProvider.overrideWith(FixedSession.new),
          razorpayGatewayProvider.overrideWithValue(FakeRazorpay()),
        ],
        child: const MaterialApp(home: Scaffold(body: WalletScreen())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Purchases unavailable'), findsOneWidget);
    expect(find.text('No transactions yet'), findsOneWidget);
  });

  testWidgets('wallet shows neutral copy when the lock is off', (tester) async {
    final transport = FakeTransport()
      ..reply('GET', '/wallet', 200, {
        'data': {
          'balance': 5,
          'payments': {'enabled': true, 'provider': 'razorpay'},
        },
      })
      ..reply('GET', '/wallet/packages', 200, {'data': []})
      ..reply('GET', '/wallet/transactions', 200, {
        'data': [],
        'meta': {'current_page': 1, 'last_page': 1},
      });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customerApiProvider.overrideWithValue(testApi(transport)),
          sessionControllerProvider.overrideWith(FixedSession.new),
          razorpayGatewayProvider.overrideWithValue(FakeRazorpay()),
        ],
        child: const MaterialApp(home: Scaffold(body: WalletScreen())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Purchases unavailable'), findsOneWidget);
    expect(
      find.text('Coin purchases are not available in the app yet.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'live call screen renders the ringing state from controller state',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            customerApiProvider.overrideWithValue(
              testApi(FakeTransport(), tokens: MemoryTokenStore()),
            ),
            sessionControllerProvider.overrideWith(FixedSession.new),
            activeCallProvider.overrideWith(_RingingCall.new),
          ],
          child: const MaterialApp(home: CallPreviewScreen()),
        ),
      );
      await tester.pump();
      expect(find.text('Ananya · Video call'), findsOneWidget);
      expect(find.text('RINGING'), findsOneWidget);
      expect(find.text('Calling Ananya…'), findsOneWidget);
      expect(find.text('560 coins left · 40/min'), findsOneWidget);
      expect(find.text('Mic'), findsOneWidget);
      expect(find.text('Camera'), findsOneWidget);
      expect(find.text('Flip'), findsOneWidget);
      expect(find.text('+1 min'), findsNothing);
      expect(find.byTooltip('End call'), findsOneWidget);
    },
  );

  testWidgets('registration sends a free-text city and the account type', (
    tester,
  ) async {
    final transport = FakeTransport()
      ..reply('POST', '/app/auth/register', 201, {
        'token': 'tok',
        'user': {
          'id': 3,
          'name': 'Asha Rao',
          'profile_type': 'girl',
          'city': 'Kochi',
          'notifications_enabled': false,
        },
      });
    final router = GoRouter(
      initialLocation: '/register',
      routes: [
        GoRoute(
          path: '/register',
          builder: (context, state) => const RegisterScreen(
            phone: '+919999999999',
            challengeId: '5f0c1f0e-6f7f-4b8b-8a43-4c1e9a8f2a10',
            registrationToken: '1234567890abcdefABCDEF1234',
          ),
        ),
        GoRoute(
          path: '/setup',
          builder: (context, state) => const Scaffold(body: Text('setup')),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customerApiProvider.overrideWithValue(
            testApi(transport, tokens: MemoryTokenStore()),
          ),
          demoRepositoryProvider.overrideWithValue(MemoryDemoRepository()),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, 'City'), findsOneWidget);
    expect(find.byType(DropdownButtonFormField<int>), findsNothing);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full name'),
      'Asha Rao',
    );
    await tester.enterText(find.widgetWithText(TextFormField, 'City'), 'Kochi');
    await tester.tap(find.text('Girl'));
    await tester.tap(find.text('I am 18+ and accept the demo terms.'));
    await tester.pump();
    await tester.ensureVisible(find.text('Create account').last);
    await tester.tap(find.text('Create account').last);
    await tester.pumpAndSettle();

    final body = transport.bodyOf(
      transport.sent('POST', '/app/auth/register').single,
    );
    expect(body['city'], 'Kochi');
    expect(body.containsKey('city_id'), isFalse);
    expect(body['account_type'], 'girl');
    expect(body['name'], 'Asha Rao');
    expect(body['adult_consent'], true);
    expect(body['registration_token'], '1234567890abcdefABCDEF1234');
    expect(find.text('setup'), findsOneWidget);
  });
}
