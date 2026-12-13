// Explore's member cards: the same ProfileCard as Online now, with the
// actions that suit each member and the viewer's role.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_event.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/pages/explore_page.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../../fakes/chat/chat_kit.dart' show pumpUntil;
import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/discovery/discovery_kit.dart';
import '../../fakes/support/module_test_kit.dart';

final _en = appText;

Future<FakeHttpAdapter> _pump(
  WidgetTester tester, {
  required String role,
  required List<Map<String, Object?>> members,
  Size? size,
  double textScale = 1,
}) async {
  if (size == null) {
    useTallScreen(tester);
  } else {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }
  final kit = ModuleTestKit();
  final discovery = DiscoveryKit(kit, role: role);
  kit.adapter.reply('GET', '/home/explore', 200, pageJson(members));
  kit.adapter.reply('PUT', '/home/interactions/1', 200, {'ok': true});
  kit.adapter.reply('PUT', '/home/interactions/5', 200, {'ok': true});
  addTearDown(() async {
    AppToast.dismiss();
    await tester.pumpWidget(const SizedBox());
    await discovery.dispose();
    await kit.dispose();
  });
  await pumpRouted(
    tester,
    mediaAuth: discovery.mediaAuth,
    initial: AppRoutes.explore,
    routes: [
      GoRoute(
        path: AppRoutes.explore,
        builder: (context, state) => Scaffold(
          body: MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: BlocProvider(
              create: (_) =>
                  discovery.exploreBloc()..add(const ExploreStarted()),
              child: const ExplorePage(),
            ),
          ),
        ),
      ),
      stubRoute(AppRoutes.memberProfile, 'page-member'),
    ],
  );
  return kit.adapter;
}

void main() {
  testWidgets('a boy sees girls with a heart and the actions they offer', (
    tester,
  ) async {
    final adapter = await _pump(
      tester,
      role: 'boy',
      members: [
        memberJson(1, 'Mira', online: true),
        memberJson(2, 'Isha', actions: ['chat']),
      ],
    );
    expect(find.byKey(const ValueKey('online-like-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('online-video-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('online-audio-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('online-chat-1')), findsOneWidget);
    // Isha only offers chat.
    expect(find.byKey(const ValueKey('online-video-2')), findsNothing);
    expect(find.byKey(const ValueKey('online-audio-2')), findsNothing);
    expect(find.byKey(const ValueKey('online-chat-2')), findsOneWidget);
    // Only the online member shows the badge.
    expect(find.text(_en.discoveryOnlineBadge), findsOneWidget);
    // The old details lines are gone.
    expect(find.text('Designer'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('online-like-1')));
    await pumpUntil(
      tester,
      () => adapter.sent('PUT', '/home/interactions/1').isNotEmpty,
    );
    await tester.pumpAndSettle();
    expect(adapter.sent('PUT', '/home/interactions/1'), hasLength(1));
    // The server accepted the like: the boy sees it confirmed.
    expect(find.text('You liked Mira.'), findsOneWidget);
  });

  testWidgets('a girl sees boys with Interest and chat, no heart', (
    tester,
  ) async {
    final adapter = await _pump(
      tester,
      role: 'girl',
      members: [memberJson(5, 'Arjun', role: 'boy', online: true)],
    );
    expect(find.byKey(const ValueKey('online-interest-5')), findsOneWidget);
    expect(find.byKey(const ValueKey('online-chat-5')), findsOneWidget);
    expect(find.byKey(const ValueKey('online-like-5')), findsNothing);
    expect(find.byKey(const ValueKey('online-video-5')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('online-interest-5')));
    await pumpUntil(
      tester,
      () => adapter.sent('PUT', '/home/interactions/5').isNotEmpty,
    );
    await tester.pumpAndSettle();
    expect(adapter.sent('PUT', '/home/interactions/5'), hasLength(1));
    expect(find.text('Interest sent to Arjun.'), findsOneWidget);
  });

  testWidgets('tapping the photo opens the profile', (tester) async {
    await _pump(tester, role: 'boy', members: [memberJson(1, 'Mira')]);
    await tester.tap(find.byKey(const ValueKey('explore-1')));
    await tester.pumpAndSettle();
    expect(find.text('page-member'), findsOneWidget);
  });

  for (final role in const ['boy', 'girl']) {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('no overflow at 320 dp, text scale $scale ($role viewer)', (
        tester,
      ) async {
        await _pump(
          tester,
          role: role,
          size: const Size(320, 1600),
          textScale: scale,
          members: [
            for (var i = 1; i <= 4; i++)
              memberJson(
                i,
                'A very long member name $i',
                role: role == 'boy' ? 'girl' : 'boy',
                online: i.isEven,
              ),
          ],
        );
        expect(tester.takeException(), isNull);
      });
    }
  }
}
