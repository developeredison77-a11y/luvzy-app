// Settings, Safety, Help, Delete account and Edit profile open from My
// profile on top of it, so Back returns there. The complete-profile note
// opens Edit profile on top of Explore.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/discovery/presentation/widgets/complete_profile_note.dart';
import 'package:luvzy_app/modules/profile/my_profile/presentation/bloc/my_profile_event.dart';
import 'package:luvzy_app/modules/profile/my_profile/presentation/bloc/my_profile_bloc.dart';
import 'package:luvzy_app/modules/profile/my_profile/presentation/pages/my_profile_page.dart';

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

  Future<void> pumpProfile(WidgetTester tester) async {
    // No photo, so the widget test makes no image request.
    final account = accountJson();
    kit.adapter.reply('GET', '/auth/me', 200, {
      'user': {...(account['user']! as Map<String, Object?>), 'photo': null},
    });
    useTallScreen(tester);
    await pumpRouted(
      tester,
      mediaAuth: profile.mediaAuth,
      initial: AppRoutes.myProfile,
      routes: [
        GoRoute(
          path: AppRoutes.myProfile,
          builder: (_, _) => BlocProvider<MyProfileBloc>(
            create: (_) =>
                profile.myProfileBloc()..add(const MyProfileStarted()),
            child: const MyProfilePage(),
          ),
        ),
        stubRoute(AppRoutes.settings, 'settings page'),
        stubRoute(AppRoutes.safety, 'safety page'),
        stubRoute(AppRoutes.help, 'help page'),
        stubRoute(AppRoutes.deleteAccount, 'delete page'),
        stubRoute(AppRoutes.editProfile, 'edit page'),
      ],
    );
  }

  Future<void> tapAndBack(
    WidgetTester tester,
    Finder target,
    String page,
  ) async {
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
    expect(find.text(page), findsOneWidget);
    // System back pops to My profile (the page is on top of it).
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(page), findsNothing);
    expect(find.byType(MyProfilePage), findsOneWidget);
  }

  testWidgets('Back from Settings returns to My profile', (tester) async {
    await pumpProfile(tester);
    await tapAndBack(tester, find.text(en.commonNavSettings), 'settings page');
  });

  testWidgets('Back from Safety returns to My profile', (tester) async {
    await pumpProfile(tester);
    await tapAndBack(
      tester,
      find.text(en.commonNavSafetyCenter),
      'safety page',
    );
  });

  testWidgets('Back from Help returns to My profile', (tester) async {
    await pumpProfile(tester);
    await tapAndBack(tester, find.text(en.commonNavHelpFaq), 'help page');
  });

  testWidgets('Back from Delete account returns to My profile', (tester) async {
    await pumpProfile(tester);
    await tapAndBack(
      tester,
      find.text(en.safetyDeleteAccountAction),
      'delete page',
    );
  });

  testWidgets('Back from Edit profile returns to My profile', (tester) async {
    await pumpProfile(tester);
    await tapAndBack(
      tester,
      find.byTooltip(en.profileMyProfileEditTooltip),
      'edit page',
    );
  });

  testWidgets('Back from Edit profile opened by the note returns to Explore', (
    tester,
  ) async {
    useTallScreen(tester);
    await pumpRouted(
      tester,
      mediaAuth: profile.mediaAuth,
      initial: AppRoutes.explore,
      routes: [
        GoRoute(
          path: AppRoutes.explore,
          builder: (_, _) => const Scaffold(
            body: Column(
              children: [Text('explore page'), CompleteProfileNote()],
            ),
          ),
        ),
        stubRoute(AppRoutes.editProfile, 'edit page'),
      ],
    );
    await tester.tap(find.text(en.discoveryProfileIncompleteEdit));
    await tester.pumpAndSettle();
    expect(find.text('edit page'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('explore page'), findsOneWidget);
  });
}
