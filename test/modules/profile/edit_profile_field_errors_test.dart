// A field's error message and red border go away the moment the member edits
// that field; the other fields keep theirs until they are edited too.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/modules/profile/edit_profile/presentation/bloc/edit_profile_bloc.dart';
import 'package:luvzy_app/modules/profile/edit_profile/presentation/bloc/edit_profile_event.dart';
import 'package:luvzy_app/modules/profile/edit_profile/presentation/pages/edit_profile_page.dart';

import '../../fakes/profile/profile_kit.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/field_error_finders.dart';

void main() {
  late ModuleTestKit kit;
  late ProfileKit profile;

  setUp(() {
    kit = ModuleTestKit();
    profile = ProfileKit(kit);
    profileRoutes(kit);
  });

  tearDown(() async {
    await profile.dispose();
    await kit.dispose();
  });

  Future<void> pump(WidgetTester tester) async {
    useTallScreen(tester);
    await pumpRouted(
      tester,
      mediaAuth: profile.mediaAuth,
      initial: AppRoutes.editProfile,
      routes: [
        GoRoute(
          path: AppRoutes.editProfile,
          builder: (context, state) => BlocProvider<EditProfileBloc>(
            create: (_) =>
                profile.editProfileBloc()..add(const EditProfileStarted()),
            child: const Scaffold(body: EditProfilePage()),
          ),
        ),
        stubRoute(AppRoutes.myProfile, 'my-profile-stub'),
      ],
    );
  }

  Finder field(String label) => find.widgetWithText(TextFormField, label);

  Future<void> save(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
  }

  testWidgets('a server message clears when its own field is edited', (
    tester,
  ) async {
    kit.adapter.reply('PATCH', '/home/profile', 422, {
      'message': 'Invalid.',
      'errors': {
        'city': ['City is not served.'],
        'occupation': ['Occupation is not allowed.'],
        'bio': ['Introduction is not allowed.'],
        'interests': ['Pick fewer interests.'],
        'date_of_birth': ['Date of birth is not accepted.'],
      },
    });
    await pump(tester);
    await save(tester);
    for (final message in [
      'City is not served.',
      'Occupation is not allowed.',
      'Introduction is not allowed.',
      'Pick fewer interests.',
      'Date of birth is not accepted.',
    ]) {
      expect(find.text(message), findsOneWidget);
    }

    await tester.enterText(field('City *'), 'Pune');
    await tester.pump();
    expect(find.text('City is not served.'), findsNothing);
    expect(fieldErrorText(tester, field('City *')), isNull);
    expect(find.text('Occupation is not allowed.'), findsOneWidget);
    expect(find.text('Introduction is not allowed.'), findsOneWidget);

    await tester.enterText(field('Occupation'), 'Designer');
    await tester.pump();
    expect(find.text('Occupation is not allowed.'), findsNothing);
    expect(fieldErrorText(tester, field('Occupation')), isNull);
    expect(find.text('Introduction is not allowed.'), findsOneWidget);

    await tester.enterText(field('Short introduction'), 'Hello');
    await tester.pump();
    expect(find.text('Introduction is not allowed.'), findsNothing);
    expect(find.text('Pick fewer interests.'), findsOneWidget);

    await tester.ensureVisible(find.byType(FilterChip).first);
    await tester.tap(find.byType(FilterChip).first);
    await tester.pump();
    expect(find.text('Pick fewer interests.'), findsNothing);
    expect(find.text('Date of birth is not accepted.'), findsOneWidget);

    await tester.ensureVisible(find.byIcon(Icons.calendar_today_outlined));
    await tester.tap(find.byIcon(Icons.calendar_today_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Date of birth is not accepted.'), findsNothing);
  });

  testWidgets('the form check clears when its field is edited', (tester) async {
    await pump(tester);
    await tester.enterText(field('City *'), '1');
    await save(tester);
    expect(find.text('Enter a valid city name.'), findsWidgets);
    expect(fieldErrorText(tester, field('City *')), isNotNull);
    await settleToasts(tester);

    await tester.enterText(field('City *'), '1a');
    await tester.pump();
    expect(find.text('Enter a valid city name.'), findsNothing);
    expect(fieldErrorText(tester, field('City *')), isNull);
    expect(kit.adapter.sent('PATCH', '/home/profile'), isEmpty);
    await settleToasts(tester);
  });
}
