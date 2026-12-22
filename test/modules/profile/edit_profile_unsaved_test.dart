// Edit profile asks before Back throws away edits, and never for an
// untouched form (a photo upload does not count: it saves at once).
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/profile/edit_profile/presentation/bloc/edit_profile_bloc.dart';
import 'package:luvzy_app/modules/profile/edit_profile/presentation/bloc/edit_profile_event.dart';
import 'package:luvzy_app/modules/profile/edit_profile/presentation/pages/edit_profile_page.dart';

import '../../fakes/profile/profile_kit.dart';
import '../../fakes/support/module_test_kit.dart';

void main() {
  late ModuleTestKit kit;
  late ProfileKit profile;
  final en = appText;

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
    final router = await pumpRouted(
      tester,
      mediaAuth: profile.mediaAuth,
      initial: AppRoutes.myProfile,
      routes: [
        stubRoute(AppRoutes.myProfile, 'my-profile-stub'),
        GoRoute(
          path: AppRoutes.editProfile,
          builder: (context, state) => BlocProvider<EditProfileBloc>(
            create: (_) =>
                profile.editProfileBloc()..add(const EditProfileStarted()),
            child: const Scaffold(body: EditProfilePage()),
          ),
        ),
      ],
    );
    // ignore: discarded_futures
    router.push<void>(AppRoutes.editProfile);
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.widgetWithText(TextFormField, label);

  testWidgets('an untouched form leaves without asking', (tester) async {
    await pump(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('my-profile-stub'), findsOneWidget);
    expect(find.text(en.commonDiscardTitle), findsNothing);
  });

  testWidgets('an edit asks on system back; Cancel keeps it', (tester) async {
    await pump(tester);
    await tester.enterText(field('Occupation'), 'Designer');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(en.commonDiscardTitle), findsOneWidget);
    await tester.tap(find.text(en.commonActionCancel));
    await tester.pumpAndSettle();
    expect(find.text('Designer'), findsOneWidget);
    expect(find.text('my-profile-stub'), findsNothing);
  });

  testWidgets('an edit asks on the Back button; Discard returns', (
    tester,
  ) async {
    await pump(tester);
    await tester.enterText(field('Short introduction'), 'Hello there');
    await tester.pump();
    await tester.tap(find.text(en.commonNavMyProfile));
    await tester.pumpAndSettle();
    expect(find.text(en.commonDiscardTitle), findsOneWidget);
    await tester.tap(find.text(en.commonDiscardConfirm));
    await tester.pumpAndSettle();
    expect(find.text('my-profile-stub'), findsOneWidget);
  });

  testWidgets('an interest change counts, undoing it does not', (tester) async {
    await pump(tester);
    final chip = find.byType(FilterChip).first;
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pump();
    await tester.tap(chip);
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(en.commonDiscardTitle), findsNothing);
    expect(find.text('my-profile-stub'), findsOneWidget);
  });
}
