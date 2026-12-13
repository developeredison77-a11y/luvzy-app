// The branded permissions page: only off rows, Allow, settings path,
// "Not now" and Back; it never blocks Home.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/notification_permission/domain/entities/app_permission.dart';
import 'package:luvzy_app/modules/notification_permission/prompt/presentation/bloc/permissions_prompt_event.dart';
import 'package:luvzy_app/modules/notification_permission/prompt/presentation/pages/permissions_prompt_page.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../../fakes/notification_permission/notification_permission_fakes.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/pump_app.dart';

final _en = appText;

Finder _allow(AppPermission permission) =>
    find.byKey(ValueKey('permission-allow-${permission.name}'));
final _later = find.byKey(const ValueKey('permissions-prompt-later'));

void main() {
  late FakeAppPermissionsRepository permissions;

  setUp(() {
    permissions = FakeAppPermissionsRepository(
      state: {
        AppPermission.notifications: AppPermissionStatus.denied,
        AppPermission.microphone: AppPermissionStatus.permanentlyDenied,
        AppPermission.pictureInPicture: AppPermissionStatus.denied,
      },
    );
  });
  tearDown(AppToast.dismiss);

  Future<GoRouter> open(WidgetTester tester) async {
    useTallScreen(tester);
    final rig = PermissionsPromptRig(permissions: permissions);
    final router = await pumpRouted(
      tester,
      mediaAuth: testMediaAuth(),
      initial: AppRoutes.home,
      routes: [
        GoRoute(
          path: AppRoutes.home,
          builder: (context, state) => Scaffold(
            body: TextButton(
              onPressed: () => context.push(AppRoutes.permissionsPrompt),
              child: const Text('home-stub'),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.permissionsPrompt,
          builder: (context, state) => BlocProvider(
            create: (_) =>
                rig.promptBloc()..add(const PermissionsPromptStarted()),
            child: const PermissionsPromptPage(),
          ),
        ),
      ],
    );
    await tester.tap(find.text('home-stub'));
    await tester.pumpAndSettle();
    return router;
  }

  testWidgets('shows only the permissions that are off', (tester) async {
    await open(tester);

    expect(find.text(_en.permissionsPromptTitle), findsOneWidget);
    expect(find.text(_en.permissionNotificationsTitle), findsOneWidget);
    expect(find.text(_en.permissionMicrophoneTitle), findsOneWidget);
    expect(find.text(_en.permissionPipTitle), findsOneWidget);
    expect(find.text(_en.permissionCameraTitle), findsNothing);
    expect(find.text(_en.permissionNearbyTitle), findsNothing);
    expect(find.text(_en.permissionFullScreenTitle), findsNothing);
    expect(permissions.requested, isEmpty, reason: 'no prompt by itself');
    // Blocked and special-access rows say "Open settings".
    expect(find.text(_en.notificationPromptOpenSettings), findsNWidgets(2));
    expect(find.text(_en.permissionsPromptAllow), findsOneWidget);
  });

  testWidgets('Allow asks the system and the row disappears', (tester) async {
    await open(tester);

    await tester.tap(_allow(AppPermission.notifications));
    await tester.pumpAndSettle();

    expect(permissions.requested, [AppPermission.notifications]);
    expect(find.text(_en.permissionNotificationsTitle), findsNothing);
    expect(find.text(_en.permissionMicrophoneTitle), findsOneWidget);
  });

  testWidgets('a blocked row opens the settings, not the prompt', (
    tester,
  ) async {
    await open(tester);

    await tester.tap(_allow(AppPermission.microphone));
    await tester.pumpAndSettle();

    expect(permissions.settingsOpened, [AppPermission.microphone]);
    expect(permissions.requested, isEmpty);
    expect(find.text(_en.permissionMicrophoneTitle), findsOneWidget);
  });

  testWidgets('Not now closes the page and asks nothing', (tester) async {
    await open(tester);

    await tester.tap(_later);
    await tester.pumpAndSettle();

    expect(permissions.requested, isEmpty);
    expect(find.text('home-stub'), findsOneWidget);
  });

  testWidgets('system Back closes the page: Home is never blocked', (
    tester,
  ) async {
    final router = await open(tester);

    router.pop();
    await tester.pumpAndSettle();

    expect(find.text('home-stub'), findsOneWidget);
    expect(permissions.requested, isEmpty);
  });

  testWidgets('the page closes by itself when the last row is granted', (
    tester,
  ) async {
    permissions.state
      ..[AppPermission.microphone] = AppPermissionStatus.granted
      ..[AppPermission.pictureInPicture] = AppPermissionStatus.granted;
    await open(tester);

    await tester.tap(_allow(AppPermission.notifications));
    await tester.pumpAndSettle();

    expect(find.text('home-stub'), findsOneWidget);
  });
}
