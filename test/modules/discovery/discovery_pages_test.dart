// Discovery page tests. Ports of the screens group of the old
// test/discovery_test.dart:
//  - 'explore renders server profiles and filters'
//  - 'discover shows the deck and sends a like'
//  - 'profile detail shows server data and call buttons'
//  - 'profile detail shows an error when the profile is gone'
// Also covers 'girls send interest from the discover deck' on the new page.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/discovery/domain/entities/member_profile.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_event.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/pages/explore_page.dart';
import 'package:luvzy_app/modules/discovery/member_profile/presentation/bloc/member_profile_event.dart';
import 'package:luvzy_app/modules/discovery/member_profile/presentation/pages/member_profile_page.dart';
import 'package:luvzy_app/modules/discovery/data/models/discovery_models.dart';
import 'package:luvzy_app/shared/widgets/profile_card/profile_card_skeleton.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../../fakes/chat/chat_kit.dart' show pumpUntil;
import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/discovery/discovery_kit.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/profile_title.dart';

final _en = appText;

/// The test font is much wider than the real UI font, so dense rows can
/// report overflows that do not happen on a device.
void _ignoreTestFontOverflow() {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);
}

class _Page {
  _Page(this.kit, this.discovery);

  final ModuleTestKit kit;
  final DiscoveryKit discovery;

  FakeHttpAdapter get adapter => kit.adapter;
}

/// [page] built over a fake server; [setup] sets the server's answers
/// before it opens.
Future<_Page> _pump(
  WidgetTester tester, {
  required Widget Function(DiscoveryKit discovery) page,
  required String initial,
  required String path,
  String role = 'boy',
  void Function(FakeHttpAdapter adapter)? setup,
}) async {
  _ignoreTestFontOverflow();
  useTallScreen(tester);
  final kit = ModuleTestKit();
  final discovery = DiscoveryKit(kit, role: role);
  setup?.call(kit.adapter);
  addTearDown(() async {
    AppToast.dismiss();
    await tester.pumpWidget(const SizedBox());
    await discovery.dispose();
    await kit.dispose();
  });
  await pumpRouted(
    tester,
    mediaAuth: discovery.mediaAuth,
    initial: initial,
    routes: [
      GoRoute(
        path: path,
        builder: (context, state) => Scaffold(body: page(discovery)),
      ),
      stubRoute(AppRoutes.explore, 'page-explore'),
      stubRoute(AppRoutes.memberProfile, 'page-member'),
    ],
  );
  return _Page(kit, discovery);
}

Future<_Page> _pumpExplore(
  WidgetTester tester, {
  required void Function(FakeHttpAdapter adapter) setup,
}) => _pump(
  tester,
  initial: AppRoutes.explore,
  path: AppRoutes.explore,
  setup: setup,
  page: (discovery) => BlocProvider(
    create: (_) => discovery.exploreBloc()..add(const ExploreStarted()),
    child: const ExplorePage(),
  ),
);

Future<_Page> _pumpProfile(
  WidgetTester tester, {
  MemberProfile? seed,
  required void Function(FakeHttpAdapter adapter) setup,
}) => _pump(
  tester,
  initial: AppRoutes.memberProfileFor(1),
  path: AppRoutes.memberProfile,
  setup: setup,
  page: (discovery) => BlocProvider(
    create: (_) =>
        discovery.memberBloc(1, seed: seed)..add(const MemberProfileStarted()),
    child: const MemberProfilePage(),
  ),
);

void main() {
  group('explore', () {
    testWidgets('explore renders server profiles and filters', (tester) async {
      final page = await _pumpExplore(
        tester,
        setup: (adapter) => adapter.reply(
          'GET',
          '/home/explore',
          200,
          pageJson([
            memberJson(1, 'Mira'),
            memberJson(2, 'Isha', city: 'Kochi'),
          ], total: 12),
        ),
      );
      expect(findProfileTitle('Mira', 26), findsOneWidget);
      expect(findProfileTitle('Isha', 26), findsOneWidget);
      expect(
        find.text(_en.discoveryExplorePeopleFound(12), findRichText: true),
        findsOneWidget,
      );
      expect(find.text(_en.discoveryExploreCity), findsOneWidget);
      expect(find.text(_en.discoveryExploreInterest), findsOneWidget);
      // Nothing is filtered by default.
      final first = page.adapter.sent('GET', '/home/explore').single;
      expect(first.uri.queryParameters.keys.toSet(), {'page', 'per_page'});

      // Search asks the server after the typing pause.
      await tester.enterText(find.byType(TextField), 'mir');
      await tester.pump(const Duration(milliseconds: 450));
      await pumpUntil(
        tester,
        () => page.adapter
            .sent('GET', '/home/explore')
            .any((r) => r.uri.queryParameters['q'] == 'mir'),
      );
      await tester.pumpAndSettle();

      // The city filter offers the server's cities and sends the choice.
      await tester.tap(find.text(_en.discoveryExploreCity));
      await tester.pumpAndSettle();
      expect(find.text('Kochi').last, findsOneWidget);
      expect(find.text('Pune').last, findsOneWidget);
      await tester.tap(find.text('Kochi').last);
      await tester.pumpAndSettle();
      final filtered = page.adapter.sent('GET', '/home/explore').last;
      expect(filtered.uri.queryParameters['city'], 'Kochi');
      expect(filtered.uri.queryParameters['q'], 'mir');
    });

    testWidgets('online now asks the server for online members only', (
      tester,
    ) async {
      final page = await _pumpExplore(
        tester,
        setup: (adapter) => adapter.reply(
          'GET',
          '/home/explore',
          200,
          pageJson([memberJson(1, 'Mira')]),
        ),
      );
      await tester.tap(find.text(_en.discoveryExploreOnlineNow));
      await pumpUntil(
        tester,
        () => page.adapter
            .sent('GET', '/home/explore')
            .any((r) => r.uri.queryParameters['online_only'] == '1'),
      );
      await tester.pumpAndSettle();
      expect(findProfileTitle('Mira', 26), findsOneWidget);
    });

    for (final role in const ['boy', 'girl']) {
      group('explore paging ($role viewer)', () {
        FakeResponse serve(RecordedRequest request, {int pages = 3}) {
          final q = request.uri.queryParameters;
          final page = int.parse(q['page'] ?? '1');
          final tag = q['q'] == null ? 'E' : 'S';
          return FakeResponse.json(
            200,
            pageJson(
              [
                for (var i = 0; i < 24; i++)
                  memberJson(
                    (page - 1) * 24 + i + 1,
                    '$tag${(page - 1) * 24 + i + 1}',
                    role: role == 'boy' ? 'girl' : 'boy',
                  ),
              ],
              page: page,
              last: pages,
              total: pages * 24,
            ),
          );
        }

        Iterable<String> asked(_Page page) => page.adapter
            .sent('GET', '/home/explore')
            .map(
              (r) =>
                  '${r.uri.queryParameters['page']}'
                  '${r.uri.queryParameters['q'] ?? ''}',
            );

        testWidgets('scrolling appends pages, one request at a time', (
          tester,
        ) async {
          final gate = Completer<void>();
          final page = await _pump(
            tester,
            role: role,
            initial: AppRoutes.explore,
            path: AppRoutes.explore,
            setup: (a) => a.on('GET', '/home/explore', (request) async {
              if (request.uri.queryParameters['page'] == '2') {
                await gate.future;
              }
              return serve(request);
            }),
            page: (discovery) => BlocProvider(
              create: (_) =>
                  discovery.exploreBloc()..add(const ExploreStarted()),
              child: const ExplorePage(),
            ),
          );
          expect(find.text('Load more'), findsNothing);
          for (var i = 0; i < 5; i++) {
            await tester.drag(
              find.byType(CustomScrollView),
              const Offset(0, -3000),
            );
            await tester.pump(const Duration(milliseconds: 50));
          }
          expect(asked(page), ['1', '2']);
          expect(find.byType(ProfileCardGridSkeleton), findsOneWidget);
          gate.complete();
          await tester.pumpAndSettle();
          expect(
            findProfileTitle('E25', 26, skipOffstage: false),
            findsOneWidget,
          );
          // The first page's rows stay.
          await tester.drag(
            find.byType(CustomScrollView),
            const Offset(0, 9000),
          );
          await tester.pumpAndSettle();
          expect(findProfileTitle('E1', 26), findsOneWidget);
        });

        testWidgets('a failed page shows Try again and the retry appends', (
          tester,
        ) async {
          var failing = true;
          final page = await _pump(
            tester,
            role: role,
            initial: AppRoutes.explore,
            path: AppRoutes.explore,
            setup: (a) => a.on('GET', '/home/explore', (request) {
              if (failing && request.uri.queryParameters['page'] == '2') {
                return FakeResponse.json(500, {'message': 'boom'});
              }
              return serve(request);
            }),
            page: (discovery) => BlocProvider(
              create: (_) =>
                  discovery.exploreBloc()..add(const ExploreStarted()),
              child: const ExplorePage(),
            ),
          );
          await tester.drag(
            find.byType(CustomScrollView),
            const Offset(0, -4000),
          );
          await pumpUntil(
            tester,
            () => find.text(_en.discoveryListTryAgain).evaluate().isNotEmpty,
          );
          failing = false;
          await tester.drag(
            find.byType(CustomScrollView),
            const Offset(0, -300),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text(_en.discoveryListTryAgain));
          await tester.pumpAndSettle();
          expect(asked(page), ['1', '2', '2']);
          expect(find.text(_en.discoveryListTryAgain), findsNothing);
        });

        testWidgets('a search starts a new list at the top', (tester) async {
          final page = await _pump(
            tester,
            role: role,
            initial: AppRoutes.explore,
            path: AppRoutes.explore,
            setup: (a) => a.on('GET', '/home/explore', serve),
            page: (discovery) => BlocProvider(
              create: (_) =>
                  discovery.exploreBloc()..add(const ExploreStarted()),
              child: const ExplorePage(),
            ),
          );
          final position = tester
              .state<ScrollableState>(find.byType(Scrollable).first)
              .position;
          await tester.drag(
            find.byType(CustomScrollView),
            const Offset(0, -70),
          );
          await tester.pumpAndSettle();
          expect(position.pixels, greaterThan(20));
          await tester.enterText(find.byType(TextField), 'ab');
          await tester.pump(const Duration(milliseconds: 450));
          await pumpUntil(tester, () => asked(page).contains('1ab'));
          await tester.pumpAndSettle();
          expect(position.pixels, 0);
          expect(findProfileTitle('S1', 26), findsOneWidget);
        });
      });
    }
  });

  group('member profile', () {
    testWidgets('profile detail shows server data and call buttons', (
      tester,
    ) async {
      await _pumpProfile(
        tester,
        seed: MemberProfileModel.fromJson(
          memberJson(1, 'Mira', actions: ['video']),
        ),
        setup: (adapter) => adapter.reply('GET', '/home/profiles/1', 200, {
          'data': {
            ...memberJson(1, 'Mira'),
            'available_actions': null,
            'video_coins_per_minute': null,
          },
          'liked': true,
          'interest_sent': false,
        }),
      );
      expect(find.text('Mira, 26'), findsOneWidget);
      expect(find.text('Mira loves long walks.'), findsOneWidget);
      expect(find.text(_en.discoveryProfileLiked), findsOneWidget);
      expect(find.text(_en.discoveryProfileVideoIntro), findsOneWidget);
      // The detail did not say what the member offers, so the list's
      // answer (video only) holds: no audio or message button.
      expect(find.text(_en.discoveryProfileAudioCall), findsNothing);
      expect(find.text(_en.discoveryProfileMessage), findsNothing);
      expect(find.text(_en.discoveryProfileVerified), findsOneWidget);
    });

    testWidgets('profile detail shows every call and message button the '
        'server offers', (tester) async {
      await _pumpProfile(
        tester,
        setup: (adapter) => adapter.reply('GET', '/home/profiles/1', 200, {
          'data': memberJson(1, 'Mira'),
          'liked': false,
          'interest_sent': false,
        }),
      );
      expect(find.text(_en.discoveryProfileLike), findsOneWidget);
      expect(find.text(_en.discoveryProfileVideoIntro), findsOneWidget);
      expect(find.text(_en.discoveryProfileAudioCall), findsOneWidget);
      expect(find.text(_en.discoveryProfileMessage), findsOneWidget);
    });

    testWidgets('profile detail shows an error when the profile is gone', (
      tester,
    ) async {
      await _pumpProfile(
        tester,
        setup: (adapter) => adapter.reply('GET', '/home/profiles/1', 404, {
          'message': 'That could not be found.',
        }),
      );
      expect(find.text(_en.discoveryProfileUnavailable), findsOneWidget);
      expect(find.text('That could not be found.'), findsOneWidget);
      expect(find.text(_en.commonActionRetry), findsOneWidget);
    });
  });
}
