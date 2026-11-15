import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:integration_test/integration_test.dart';
import 'package:luvzy_app/main.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('guest can register with demo OTP and reach role-aware home', (
    tester,
  ) async {
    await tester.pumpWidget(const LuvzyApp());
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Create your account'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full name'),
      'Taylor Sample',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Mobile number'),
      '9876543210',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'City'),
      'Bengaluru',
    );
    await tester.tap(find.text('Date of birth'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('I am 18+ and accept the demo terms.'));
    await tester.tap(find.text('Continue').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '123456');
    await tester.tap(find.text('Verify'));
    await tester.pumpAndSettle();
    expect(find.text('Make it yours.'), findsOneWidget);
    await tester.tap(find.text('Start discovering'));
    await tester.pumpAndSettle();
    expect(find.text('Call & connect'), findsOneWidget);
  });
}
