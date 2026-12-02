// Discovery page tests. Ports of the screens group of the old
// test/discovery_test.dart:
//  - 'explore renders server profiles and filters'
//  - 'discover shows the deck and sends a like'
//  - 'profile detail shows server data and call buttons'
//  - 'profile detail shows an error when the profile is gone'
// Also covers 'girls send interest from the discover deck' on the new page.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/discovery/discover/presentation/bloc/discover_event.dart';
import 'package:luvzy_app/modules/discovery/discover/presentation/pages/discover_page.dart';
import 'package:luvzy_app/modules/discovery/domain/entities/member_profile.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_event.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/pages/explore_page.dart';
import 'package:luvzy_app/modules/discovery/member_profile/presentation/bloc/member_profile_event.dart';
import 'package:luvzy_app/modules/discovery/member_profile/presentation/pages/member_profile_page.dart';
import 'package:luvzy_app/modules/discovery/data/models/discovery_models.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../../fakes/chat/chat_kit.dart' show pumpUntil;
import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/discovery/discovery_kit.dart';
import '../../fakes/support/module_test_kit.dart';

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

Future<_Page> _pumpDiscover(
  WidgetTester tester, {
  String role = 'boy',
  required void Function(FakeHttpAdapter adapter) setup,
}) => _pump(
  tester,
  initial: AppRoutes.discover,
  path: AppRoutes.discover,
  role: role,
  setup: setup,
  page: (discovery) => BlocProvider(
    create: (_) => discovery.discoverBloc()..add(const DiscoverStarted()),
    child: const DiscoverPage(),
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
      expect(find.text('Mira, 26'), findsOneWidget);
      expect(find.text('Isha, 26'), findsOneWidget);
      expect(find.text(_en.discoveryExploreTotalProfiles(12)), findsOneWidget);
      expect(find.text('Music · Travel'), findsNWidgets(2));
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
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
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
      expect(find.text('Mira, 26'), findsOneWidget);
    });
  });

  group('discover', () {
    void deckRoutes(FakeHttpAdapter adapter) => adapter
      ..reply('GET', '/home/explore', 200, pageJson([memberJson(1, 'Mira')]))
      ..reply('PUT', '/home/interactions/1', 200, {'active': true});

    testWidgets('discover shows the deck and sends a like', (tester) async {
      final page = await _pumpDiscover(tester, setup: deckRoutes);
      expect(find.text('Mira, 26'), findsOneWidget);
      expect(find.text(_en.discoveryActionPass), findsOneWidget);
      await tester.tap(find.byIcon(Icons.favorite));
      await pumpUntil(
        tester,
        () => page.adapter.sent('PUT', '/home/interactions/1').isNotEmpty,
      );
      await tester.pumpAndSettle();
      expect(page.adapter.sent('PUT', '/home/interactions/1').single.json, {
        'type': 'like',
        'active': true,
      });
      expect(find.text(_en.discoveryToastSavedToLikes('Mira')), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('a refused like shows the server reason and is not saved as '
        'liked', (tester) async {
      final page = await _pumpDiscover(
        tester,
        setup: (adapter) {
          deckRoutes(adapter);
          adapter.reply('PUT', '/home/interactions/1', 403, {
            'message': 'Not allowed.',
          });
        },
      );
      await tester.tap(find.byIcon(Icons.favorite));
      await pumpUntil(
        tester,
        () => find.text('Not allowed.').evaluate().isNotEmpty,
      );
      expect(find.text(_en.discoveryToastSavedToLikes('Mira')), findsNothing);
      expect(page.adapter.sent('PUT', '/home/interactions/1'), hasLength(1));
      await settleToasts(tester);
    });

    testWidgets('girls send interest from the discover deck', (tester) async {
      final page = await _pumpDiscover(
        tester,
        role: 'girl',
        setup: (adapter) => adapter
          ..reply(
            'GET',
            '/home/explore',
            200,
            pageJson([memberJson(1, 'Arun', role: 'boy')]),
          )
          ..reply('PUT', '/home/interactions/1', 200, {'active': true}),
      );
      await tester.tap(find.byIcon(Icons.favorite_border));
      await pumpUntil(
        tester,
        () => page.adapter.sent('PUT', '/home/interactions/1').isNotEmpty,
      );
      await tester.pumpAndSettle();
      expect(page.adapter.sent('PUT', '/home/interactions/1').single.json, {
        'type': 'interest',
        'active': true,
      });
      expect(find.text(_en.discoveryActionUndo), findsOneWidget);
      await settleToasts(tester);
    });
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
