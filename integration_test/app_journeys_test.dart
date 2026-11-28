import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:luvzy_app/core/network/customer_api.dart';
import 'package:luvzy_app/features/profile/presentation/state/demo_controller.dart';
import 'package:luvzy_app/main.dart';

import '../test/support/fakes.dart';

/// Answers the sign-up journey itself and reports every other endpoint as
/// temporarily unavailable, so the journey needs neither a backend nor a
/// network and the screens after it show their error states.
class _JourneyTransport extends FakeTransport {
  @override
  Future<ApiResponse> send(ApiRequest request) async {
    try {
      return await super.send(request);
    } on StateError {
      return jsonResponse(503, {'message': 'Not available in this test.'});
    }
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a new member verifies a number, registers and reaches home', (
    tester,
  ) async {
    const registrationToken = '1234567890abcdefABCDEF1234';
    final account = {
      'id': 9,
      'name': 'Taylor Sample',
      'profile_type': 'boy',
      'city': 'Bengaluru',
      'date_of_birth': null,
      'notifications_enabled': false,
    };
    final transport = _JourneyTransport()
      ..reply('POST', '/app/auth/otp/request', 200, {
        'challenge_id': 'challenge-1',
        'message': 'Enter the code we sent you.',
      })
      ..reply('POST', '/app/auth/otp/verify', 200, {
        'registration_required': true,
        'challenge_id': 'challenge-1',
        'registration_token': registrationToken,
      })
      ..reply('POST', '/app/auth/register', 200, {
        'token': 'member-token',
        'user': account,
      })
      ..reply('GET', '/app/auth/me', 200, {'user': account})
      ..reply('GET', '/home', 200, {
        'profile': {'id': 9, 'name': 'Taylor Sample'},
      })
      ..reply('PATCH', '/home/profile', 200, {'message': 'Profile saved.'});

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customerApiProvider.overrideWithValue(
            CustomerApi(
              tokenStore: MemoryTokenStore(),
              transport: transport,
              baseUrl: 'https://api.test',
            ),
          ),
          demoRepositoryProvider.overrideWithValue(MemoryDemoRepository()),
        ],
        child: const LuvzyApp(),
      ),
    );
    // The session resolves first (boot screen), then the router moves to the
    // welcome screen, which plays a looping video and so never settles.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    // Welcome -> sign-in with registration intent.
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(find.text('SECURE REGISTRATION'), findsOneWidget);

    // Mobile number -> verification code.
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Mobile number'),
      '9876543210',
    );
    await tester.tap(find.text('Send verification code'));
    await tester.pumpAndSettle();
    expect(find.text('Enter verification code'), findsOneWidget);

    final boxes = find.byType(TextField);
    expect(boxes, findsNWidgets(6));
    for (var i = 0; i < 6; i++) {
      await tester.enterText(boxes.at(i), '${i + 1}');
      await tester.pump();
    }
    await tester.tap(find.text('Verify and sign in'));
    await tester.pumpAndSettle();

    // A new number continues to the profile form.
    expect(find.text('Create account'), findsWidgets);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full name'),
      'Taylor Sample',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'City'),
      'Bengaluru',
    );
    await tester.tap(find.text('I am 18+ and accept the demo terms.'));
    await tester.pump();
    await tester.ensureVisible(find.text('Create account').last);
    await tester.tap(find.text('Create account').last);
    await tester.pumpAndSettle();

    final register = transport.sent('POST', '/app/auth/register').single;
    expect(transport.bodyOf(register)['registration_token'], registrationToken);
    expect(transport.bodyOf(register)['adult_consent'], true);

    // Profile setup asks for an adult date of birth.
    expect(find.text('Make it yours.'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextFormField, 'Date of birth *'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start discovering'));
    await tester.pumpAndSettle();
    expect(transport.sent('PATCH', '/home/profile'), hasLength(1));

    // Home for a boy account.
    expect(find.text('Call & connect'), findsOneWidget);
  });
}
