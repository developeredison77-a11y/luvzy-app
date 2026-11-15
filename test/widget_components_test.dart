import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/constants/app_tokens.dart';
import 'package:luvzy_app/core/widgets/app_widgets.dart';
import 'package:luvzy_app/features/discovery/data/datasources/local_profile_data_source.dart';

void main() {
  testWidgets('shared card and profile avatar render with accessible content', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: AppCard(
              child: Row(
                children: [
                  ProfileAvatar(person: demoPeople.first, size: 44),
                  SizedBox(width: 10),
                  Text('Ananya, 26'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Ananya, 26'), findsOneWidget);
    expect(find.byType(ProfileAvatar), findsOneWidget);
    expect(AppTokens.background, const Color(0xFF090B18));
  });

  testWidgets('gradient button exposes its label and responds to taps', (
    tester,
  ) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: GradientButton(
              label: 'Continue',
              onPressed: () => tapped = true,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Continue'));
    expect(tapped, isTrue);
  });
}
