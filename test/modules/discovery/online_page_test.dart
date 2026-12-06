import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/discovery/domain/entities/explore.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_event.dart';
import 'package:luvzy_app/modules/discovery/online/presentation/pages/online_page.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../../fakes/chat/chat_kit.dart' show pumpUntil;
import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/discovery/discovery_kit.dart';
import '../../fakes/support/module_test_kit.dart';

final _en = appText;

/// The test font is wider than the real one: ignore overflow reports.
void _ignoreTestFontOverflow() {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);
}

Future<FakeHttpAdapter> _pump(
  WidgetTester tester, {
  String role = 'boy',
  double bottomInset = 0,
  required void Function(FakeHttpAdapter adapter) setup,
}) async {
  _ignoreTestFontOverflow();
  useTallScreen(tester);
  final kit = ModuleTestKit();
  final discovery = DiscoveryKit(kit, role: role);
  setup(kit.adapter);
  addTearDown(() async {
    AppToast.dismiss();
    await tester.pumpWidget(const SizedBox());
    await discovery.dispose();
    await kit.dispose();
  });
  await pumpRouted(
    tester,
    mediaAuth: discovery.mediaAuth,
    initial: AppRoutes.online,
    routes: [
      GoRoute(
        path: AppRoutes.online,
        builder: (context, state) => Scaffold(
          // The shell reports the sticky random-call pill as bottom padding.
          body: MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(padding: EdgeInsets.only(bottom: bottomInset)),
            child: BlocProvider(
              create: (_) =>
                  discovery.exploreBloc(ExploreScope.onlineNow)
                    ..add(const ExploreStarted()),
              child: const OnlinePage(),
            ),
          ),
        ),
      ),
      stubRoute(AppRoutes.explore, 'page-explore'),
      stubRoute(AppRoutes.memberProfile, 'page-member'),
    ],
  );
  return kit.adapter;
}

void main() {
  testWidgets('a boy sees girls with like and call buttons', (tester) async {
    final adapter = await _pump(
      tester,
      setup: (a) => a.reply(
        'GET',
        '/home/explore',
        200,
        pageJson([
          memberJson(1, 'Mira', online: true),
          memberJson(2, 'Isha', online: true, actions: ['chat']),
        ]),
      ),
    );
    expect(find.text(_en.discoveryOnlineEyebrow.toUpperCase()), findsOneWidget);
    expect(find.text(_en.discoveryExploreOnlineNow), findsOneWidget);
    expect(find.text('Mira, 26'), findsOneWidget);
    expect(find.text('Isha, 26'), findsOneWidget);
    expect(find.text(_en.discoveryOnlineBadge), findsNWidgets(2));
    expect(find.byKey(const ValueKey('online-like-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('online-video-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('online-audio-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('online-chat-1')), findsOneWidget);
    // Isha only offers chat.
    expect(find.byKey(const ValueKey('online-video-2')), findsNothing);
    expect(find.byKey(const ValueKey('online-chat-2')), findsOneWidget);
    final query = adapter.sent('GET', '/home/explore').single.uri;
    expect(query.queryParameters['online_only'], '1');
    expect(query.queryParameters['per_page'], '24');
  });

  testWidgets('a girl sees boys with an interest button', (tester) async {
    await _pump(
      tester,
      role: 'girl',
      setup: (a) => a.reply(
        'GET',
        '/home/explore',
        200,
        pageJson([memberJson(5, 'Arjun', role: 'boy', online: true)]),
      ),
    );
    expect(find.byKey(const ValueKey('online-interest-5')), findsOneWidget);
    expect(find.text(_en.discoveryActionInterest), findsOneWidget);
    expect(find.byKey(const ValueKey('online-video-5')), findsNothing);
    expect(find.byKey(const ValueKey('online-like-5')), findsNothing);
  });

  testWidgets('the list ends above the shell bottom inset', (tester) async {
    Future<double> maxExtent(double inset) async {
      await _pump(
        tester,
        bottomInset: inset,
        setup: (a) => a.reply(
          'GET',
          '/home/explore',
          200,
          pageJson([
            for (var i = 1; i <= 12; i++) memberJson(i, 'Name$i', online: true),
          ]),
        ),
      );
      final scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      return scrollable.position.maxScrollExtent;
    }

    final plain = await maxExtent(0);
    final padded = await maxExtent(68);
    expect(padded - plain, closeTo(68, .5));
  });

  testWidgets('tapping a card opens the member profile', (tester) async {
    await _pump(
      tester,
      setup: (a) => a.reply(
        'GET',
        '/home/explore',
        200,
        pageJson([memberJson(1, 'Mira', online: true)]),
      ),
    );
    await tester.tap(find.text(_en.discoveryOnlineBadge));
    await tester.pumpAndSettle();
    expect(find.text('page-member'), findsOneWidget);
  });

  testWidgets('empty list invites to explore', (tester) async {
    final adapter = await _pump(
      tester,
      setup: (a) => a.reply('GET', '/home/explore', 200, pageJson([])),
    );
    expect(find.text(_en.discoveryExploreOnlineEmptyTitle), findsOneWidget);
    await tester.tap(find.text(_en.discoveryOnlineExploreProfiles));
    await tester.pumpAndSettle();
    expect(find.text('page-explore'), findsOneWidget);
    expect(adapter.sent('GET', '/home/explore'), hasLength(1));
  });

  testWidgets('search with no result says no profiles found', (tester) async {
    final adapter = await _pump(
      tester,
      setup: (a) => a.reply('GET', '/home/explore', 200, pageJson([])),
    );
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump(const Duration(milliseconds: 450));
    await pumpUntil(
      tester,
      () => adapter
          .sent('GET', '/home/explore')
          .any((r) => r.uri.queryParameters['q'] == 'zzz'),
    );
    await tester.pumpAndSettle();
    expect(find.text(_en.discoveryExploreEmptyTitle), findsOneWidget);
    expect(find.text(_en.discoveryExploreEmptyMessage), findsOneWidget);
  });

  testWidgets('a failed load shows an error with retry', (tester) async {
    final adapter = await _pump(
      tester,
      setup: (a) => a.reply('GET', '/home/explore', 500, {'message': 'boom'}),
    );
    expect(find.text(_en.discoveryOnlineLoadFailed), findsOneWidget);
    adapter.reply(
      'GET',
      '/home/explore',
      200,
      pageJson([memberJson(1, 'Mira', online: true)]),
    );
    await tester.tap(find.text(_en.commonActionRetry));
    await pumpUntil(tester, () => find.text('Mira, 26').evaluate().isNotEmpty);
    expect(find.text('Mira, 26'), findsOneWidget);
  });

  testWidgets('scrolling to the end loads the next page', (tester) async {
    final adapter = await _pump(
      tester,
      setup: (a) => a.on(
        'GET',
        '/home/explore',
        (request) => FakeResponse.json(
          200,
          request.uri.queryParameters['page'] == '2'
              ? pageJson(
                  [memberJson(30, 'Late', online: true)],
                  page: 2,
                  last: 2,
                  total: 13,
                )
              : pageJson(
                  [
                    for (var i = 1; i <= 12; i++)
                      memberJson(i, 'Name$i', online: true),
                  ],
                  last: 2,
                  total: 13,
                ),
        ),
      ),
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -4000));
    await pumpUntil(
      tester,
      () => adapter
          .sent('GET', '/home/explore')
          .any((r) => r.uri.queryParameters['page'] == '2'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Late, 26', skipOffstage: false), findsOneWidget);
  });
}
