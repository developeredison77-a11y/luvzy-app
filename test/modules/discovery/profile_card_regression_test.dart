// Behaviour of the listings that now draw the shared ProfileCard (Online,
// Matches, Likes, Explore): what a tap, a heart or an interest button does,
// and the loading / empty / error states, as before the redesign.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/discovery/domain/entities/explore.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_event.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/pages/explore_page.dart';
import 'package:luvzy_app/modules/discovery/likes/presentation/bloc/likes_event.dart';
import 'package:luvzy_app/modules/discovery/likes/presentation/pages/likes_page.dart';
import 'package:luvzy_app/modules/discovery/matches/presentation/pages/matches_page.dart';
import 'package:luvzy_app/modules/discovery/online/presentation/pages/online_page.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';
import 'package:luvzy_app/shared/widgets/member_avatar.dart';
import 'package:luvzy_app/shared/widgets/profile_card/profile_card.dart';
import 'package:luvzy_app/shared/widgets/profile_card/profile_card_skeleton.dart';

import '../../fakes/chat/chat_kit.dart' show pumpUntil;
import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/discovery/discovery_kit.dart';
import '../../fakes/support/module_test_kit.dart';

final _en = appText;

/// Where the listing under test pushed to.
class _Page {
  _Page(this.adapter, this.discovery);

  final FakeHttpAdapter adapter;
  final DiscoveryKit discovery;
  Object? threadExtra;
}

Future<_Page> _pump(
  WidgetTester tester,
  Widget Function(DiscoveryKit kit) page, {
  String role = 'boy',
  required void Function(FakeHttpAdapter adapter) setup,
  double width = 390,
  double scale = 1.0,
}) async {
  tester.view.physicalSize = Size(width * 2, 2600);
  tester.view.devicePixelRatio = 2;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final kit = ModuleTestKit();
  final discovery = DiscoveryKit(kit, role: role);
  setup(kit.adapter);
  final result = _Page(kit.adapter, discovery);
  addTearDown(() async {
    AppToast.dismiss();
    await tester.pumpWidget(const SizedBox());
    await discovery.dispose();
    await kit.dispose();
  });
  await pumpRouted(
    tester,
    mediaAuth: discovery.mediaAuth,
    initial: '/listing',
    routes: [
      GoRoute(
        path: '/listing',
        builder: (context, state) => Scaffold(body: page(discovery)),
      ),
      GoRoute(
        path: AppRoutes.memberProfile,
        builder: (context, state) =>
            Text('member-${state.pathParameters[AppRoutes.idParam]}'),
      ),
      GoRoute(
        path: AppRoutes.thread,
        builder: (context, state) {
          result.threadExtra = state.extra;
          return const Text('thread');
        },
      ),
      stubRoute(AppRoutes.explore, 'page-explore'),
      stubRoute(AppRoutes.likes, 'page-likes'),
    ],
  );
  return result;
}

Widget _online(DiscoveryKit kit) => BlocProvider(
  create: (_) =>
      kit.exploreBloc(ExploreScope.onlineNow)..add(const ExploreStarted()),
  child: const OnlinePage(),
);

Widget _explore(DiscoveryKit kit) => BlocProvider(
  create: (_) => kit.exploreBloc()..add(const ExploreStarted()),
  child: const ExplorePage(),
);

Widget _likes(DiscoveryKit kit) => BlocProvider(
  create: (_) => kit.likesBloc()..add(const LikesStarted()),
  child: const LikesPage(),
);

Widget _matches(DiscoveryKit kit) => MatchesPage(createBloc: kit.exploreBloc);

Finder _key(String key) => find.byKey(ValueKey(key));

/// The interest button's label: its text as a pill, or its tooltip as the
/// round heart a narrow card falls back to.
String? _label(WidgetTester tester, String key) {
  final widget = tester.widget(_key(key));
  if (widget is IconButton) return widget.tooltip;
  return tester
      .widget<Text>(find.descendant(of: _key(key), matching: find.byType(Text)))
      .data;
}

IconButton _icon(WidgetTester tester, String key) =>
    tester.widget<IconButton>(_key(key));

void _exploreReply(FakeHttpAdapter a, List<Map<String, Object?>> members) =>
    a.reply('GET', '/home/explore', 200, pageJson(members));

/// A tap on the photo of card [key] (the card's open target).
Future<void> _tapPhoto(WidgetTester tester, String key) async {
  await tester.tap(
    find.descendant(of: _key(key), matching: find.byType(MemberPhoto)),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('Online: girl members (viewer is a boy)', () {
    testWidgets('the heart likes, is disabled while pending, and unlikes', (
      tester,
    ) async {
      final gate = Completer<FakeResponse>();
      final page = await _pump(
        tester,
        _online,
        setup: (a) {
          _exploreReply(a, [memberJson(1, 'Mira', online: true)]);
          a.on('PUT', '/home/interactions/1', (_) => gate.future);
        },
      );
      expect(_icon(tester, 'online-like-1').onPressed, isNotNull);
      await tester.tap(_key('online-like-1'));
      await pumpUntil(
        tester,
        () => page.adapter.sent('PUT', '/home/interactions/1').isNotEmpty,
      );
      expect(page.adapter.sent('PUT', '/home/interactions/1').single.json, {
        'type': 'like',
        'active': true,
      });
      // Pending: the heart cannot be pressed twice.
      expect(_icon(tester, 'online-like-1').onPressed, isNull);
      expect(page.adapter.sent('PUT', '/home/interactions/1'), hasLength(1));
      gate.complete(FakeResponse.json(200, {'active': true}));
      await tester.pumpAndSettle();
      expect(_icon(tester, 'online-like-1').onPressed, isNotNull);
      expect(_icon(tester, 'online-like-1').tooltip, contains('Mira'));
      expect(
        _icon(tester, 'online-like-1').tooltip,
        _en.discoveryOnlineUnlikeLabel('Mira'),
      );
      // A second tap withdraws.
      page.adapter.reply('PUT', '/home/interactions/1', 200, {'active': false});
      await tester.tap(_key('online-like-1'));
      await tester.pumpAndSettle();
      expect(page.adapter.sent('PUT', '/home/interactions/1').last.json, {
        'type': 'like',
        'active': false,
      });
      expect(
        _icon(tester, 'online-like-1').tooltip,
        _en.discoveryOnlineLikeLabel('Mira'),
      );
    });

    testWidgets('a refused like reverts the heart and says why', (
      tester,
    ) async {
      await _pump(
        tester,
        _online,
        setup: (a) {
          _exploreReply(a, [memberJson(1, 'Mira', online: true)]);
          a.reply('PUT', '/home/interactions/1', 403, {
            'message': 'Not allowed.',
          });
        },
      );
      await tester.tap(_key('online-like-1'));
      await pumpUntil(
        tester,
        () => find.text('Not allowed.').evaluate().isNotEmpty,
      );
      expect(
        _icon(tester, 'online-like-1').tooltip,
        _en.discoveryOnlineLikeLabel('Mira'),
      );
      expect(_icon(tester, 'online-like-1').onPressed, isNotNull);
      await settleToasts(tester);
    });

    testWidgets('video, audio and chat follow the member\'s actions', (
      tester,
    ) async {
      await _pump(
        tester,
        _online,
        setup: (a) => _exploreReply(a, [
          memberJson(1, 'Mira', online: true),
          memberJson(2, 'Isha', online: true, actions: ['audio']),
          memberJson(3, 'Zoya', online: true, actions: <String>[]),
        ]),
      );
      expect(_key('online-video-1'), findsOneWidget);
      expect(_key('online-audio-1'), findsOneWidget);
      expect(_key('online-chat-1'), findsOneWidget);
      expect(_key('online-video-2'), findsNothing);
      expect(_key('online-audio-2'), findsOneWidget);
      expect(_key('online-chat-2'), findsNothing);
      expect(_key('online-video-3'), findsNothing);
      expect(_key('online-audio-3'), findsNothing);
      expect(_key('online-chat-3'), findsNothing);
      // The heart is the only control left on a member with no actions.
      expect(_key('online-like-3'), findsOneWidget);
    });

    testWidgets('chat opens the thread with this member', (tester) async {
      final page = await _pump(
        tester,
        _online,
        setup: (a) => _exploreReply(a, [memberJson(7, 'Mira', online: true)]),
      );
      await tester.tap(_key('online-chat-7'));
      await tester.pumpAndSettle();
      expect(find.text('thread'), findsOneWidget);
      final extra = page.threadExtra! as Map<String, Object?>;
      expect(extra['participantId'], 7);
      expect(extra['name'], 'Mira');
    });

    testWidgets('the photo opens that member\'s profile', (tester) async {
      await _pump(
        tester,
        _online,
        setup: (a) => _exploreReply(a, [
          memberJson(4, 'Dia', online: true),
          memberJson(8, 'Mira', online: true),
        ]),
      );
      await _tapPhoto(tester, 'online-8');
      expect(find.text('member-8'), findsOneWidget);
    });

    testWidgets('a member without a photo shows the initial', (tester) async {
      await _pump(
        tester,
        _online,
        setup: (a) => _exploreReply(a, [memberJson(1, 'Mira', online: true)]),
      );
      expect(
        find.descendant(of: _key('online-1'), matching: find.text('M')),
        findsOneWidget,
      );
    });

    testWidgets('searching asks the server and replaces the cards', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        _online,
        setup: (a) => a.on(
          'GET',
          '/home/explore',
          (request) => FakeResponse.json(
            200,
            pageJson(
              request.uri.queryParameters['q'] == 'isha'
                  ? [memberJson(2, 'Isha', online: true)]
                  : [
                      memberJson(1, 'Mira', online: true),
                      memberJson(2, 'Isha', online: true),
                    ],
            ),
          ),
        ),
      );
      expect(_key('online-1'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'isha');
      await tester.pump(const Duration(milliseconds: 450));
      await pumpUntil(
        tester,
        () => page.adapter
            .sent('GET', '/home/explore')
            .any((r) => r.uri.queryParameters['q'] == 'isha'),
      );
      await tester.pumpAndSettle();
      expect(_key('online-1'), findsNothing);
      expect(_key('online-2'), findsOneWidget);
    });

    testWidgets('loading shows card skeletons, then the cards', (tester) async {
      final gate = Completer<FakeResponse>();
      await _pump(
        tester,
        _online,
        setup: (a) => a.on('GET', '/home/explore', (_) => gate.future),
      );
      expect(find.byType(ProfileCardSkeleton), findsWidgets);
      gate.complete(
        FakeResponse.json(200, pageJson([memberJson(1, 'Mira', online: true)])),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ProfileCardSkeleton), findsNothing);
      expect(find.byType(ProfileCard), findsOneWidget);
    });
  });

  group('Online: boy members (viewer is a girl)', () {
    List<Map<String, Object?>> boys({bool? sent}) => [
      memberJson(5, 'Arjun', role: 'boy', online: true, interestSent: sent),
    ];

    testWidgets('interest sends, shows busy, then reads Interested', (
      tester,
    ) async {
      final gate = Completer<FakeResponse>();
      final page = await _pump(
        tester,
        _online,
        role: 'girl',
        setup: (a) {
          _exploreReply(a, boys());
          a.on('PUT', '/home/interactions/5', (_) => gate.future);
        },
      );
      expect(_label(tester, 'online-interest-5'), _en.discoveryActionInterest);
      await tester.tap(_key('online-interest-5'));
      await pumpUntil(
        tester,
        () => page.adapter.sent('PUT', '/home/interactions/5').isNotEmpty,
      );
      expect(page.adapter.sent('PUT', '/home/interactions/5').single.json, {
        'type': 'interest',
        'active': true,
      });
      // Busy: a spinner replaces the heart and the button is dead.
      expect(
        find.descendant(
          of: _key('online-interest-5'),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      await tester.tap(_key('online-interest-5'), warnIfMissed: false);
      await tester.pump();
      expect(page.adapter.sent('PUT', '/home/interactions/5'), hasLength(1));
      gate.complete(FakeResponse.json(200, {'active': true}));
      await tester.pumpAndSettle();
      expect(
        _label(tester, 'online-interest-5'),
        _en.discoveryOnlineInterested,
      );
      expect(
        find.descendant(
          of: _key('online-interest-5'),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsNothing,
      );
    });

    testWidgets('Interested withdraws the interest', (tester) async {
      final page = await _pump(
        tester,
        _online,
        role: 'girl',
        setup: (a) {
          _exploreReply(a, boys(sent: true));
          a.reply('PUT', '/home/interactions/5', 200, {'active': false});
        },
      );
      expect(
        _label(tester, 'online-interest-5'),
        _en.discoveryOnlineInterested,
      );
      await tester.tap(_key('online-interest-5'));
      await tester.pumpAndSettle();
      expect(page.adapter.sent('PUT', '/home/interactions/5').single.json, {
        'type': 'interest',
        'active': false,
      });
      expect(_label(tester, 'online-interest-5'), _en.discoveryActionInterest);
    });

    testWidgets('a refused interest reverts the label and says why', (
      tester,
    ) async {
      await _pump(
        tester,
        _online,
        role: 'girl',
        setup: (a) {
          _exploreReply(a, boys());
          a.reply('PUT', '/home/interactions/5', 403, {
            'message': 'Not allowed.',
          });
        },
      );
      await tester.tap(_key('online-interest-5'));
      await pumpUntil(
        tester,
        () => find.text('Not allowed.').evaluate().isNotEmpty,
      );
      expect(_label(tester, 'online-interest-5'), _en.discoveryActionInterest);
      expect(
        _label(tester, 'online-interest-5'),
        isNot(_en.discoveryOnlineInterested),
      );
      expect(
        find.descendant(
          of: _key('online-interest-5'),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsNothing,
      );
      await settleToasts(tester);
    });

    testWidgets('no like heart and no calls on a boy card', (tester) async {
      await _pump(
        tester,
        _online,
        role: 'girl',
        setup: (a) => _exploreReply(a, boys()),
      );
      expect(_key('online-like-5'), findsNothing);
      expect(_key('online-video-5'), findsNothing);
      expect(_key('online-audio-5'), findsNothing);
      expect(_key('online-chat-5'), findsOneWidget);
    });
  });

  group('Matches', () {
    List<Map<String, Object?>> girls() => [
      memberJson(1, 'Mira', online: true, liked: true),
      memberJson(2, 'Isha', city: ''),
    ];

    testWidgets('cards show the Match tag and open the profile', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        _matches,
        setup: (a) => _exploreReply(a, girls()),
      );
      expect(_key('match-1'), findsOneWidget);
      expect(_key('match-2'), findsOneWidget);
      expect(find.text(_en.discoveryMatchesTagMatch), findsNWidgets(2));
      expect(
        page.adapter
            .sent('GET', '/home/explore')
            .single
            .uri
            .queryParameters['mutual_only'],
        '1',
      );
      await _tapPhoto(tester, 'match-2');
      expect(find.text('member-2'), findsOneWidget);
    });

    testWidgets('the heart withdraws, is disabled while pending and the '
        'member leaves the list', (tester) async {
      final gate = Completer<FakeResponse>();
      final page = await _pump(
        tester,
        _matches,
        setup: (a) {
          _exploreReply(a, girls());
          a.on('PUT', '/home/interactions/1', (_) => gate.future);
        },
      );
      expect(_icon(tester, 'match-withdraw-1').onPressed, isNotNull);
      expect(
        _icon(tester, 'match-withdraw-1').tooltip,
        _en.discoveryMatchesWithdraw('Mira'),
      );
      await tester.tap(_key('match-withdraw-1'));
      await pumpUntil(
        tester,
        () => page.adapter.sent('PUT', '/home/interactions/1').isNotEmpty,
      );
      expect(page.adapter.sent('PUT', '/home/interactions/1').single.json, {
        'type': 'like',
        'active': false,
      });
      expect(_icon(tester, 'match-withdraw-1').onPressed, isNull);
      // The other card keeps its own heart.
      expect(_icon(tester, 'match-withdraw-2').onPressed, isNotNull);
      expect(page.adapter.sent('PUT', '/home/interactions/1'), hasLength(1));
      gate.complete(FakeResponse.json(200, {'active': false}));
      await tester.pumpAndSettle();
      expect(_key('match-1'), findsNothing);
      expect(_key('match-2'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('a refused withdraw keeps the card and says why', (
      tester,
    ) async {
      await _pump(
        tester,
        _matches,
        setup: (a) {
          _exploreReply(a, girls());
          a.reply('PUT', '/home/interactions/1', 403, {
            'message': 'Not allowed.',
          });
        },
      );
      await tester.tap(_key('match-withdraw-1'));
      await pumpUntil(
        tester,
        () => find.text('Not allowed.').evaluate().isNotEmpty,
      );
      expect(_key('match-1'), findsOneWidget);
      expect(_icon(tester, 'match-withdraw-1').onPressed, isNotNull);
      await settleToasts(tester);
    });

    testWidgets('the withdraw heart is the pink filled one', (tester) async {
      await _pump(tester, _matches, setup: (a) => _exploreReply(a, girls()));
      final heart = find.descendant(
        of: _key('match-withdraw-1'),
        matching: find.byIcon(Icons.favorite_rounded),
      );
      expect(heart, findsOneWidget);
    });

    testWidgets('the You liked tab asks for favourites and tags them', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        _matches,
        setup: (a) => _exploreReply(a, girls()),
      );
      await tester.tap(find.text(_en.discoveryMatchesTabLiked));
      await pumpUntil(
        tester,
        () => page.adapter
            .sent('GET', '/home/explore')
            .any((r) => r.uri.queryParameters['favorites_only'] == '1'),
      );
      await tester.pumpAndSettle();
      expect(find.text(_en.discoveryLikesRowLiked), findsWidgets);
      expect(_key('match-withdraw-1'), findsOneWidget);
    });

    testWidgets('search sends q; no result offers to clear', (tester) async {
      final page = await _pump(
        tester,
        _matches,
        setup: (a) => a.on(
          'GET',
          '/home/explore',
          (request) => FakeResponse.json(
            200,
            pageJson(request.uri.queryParameters['q'] == 'zzz' ? [] : girls()),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pump(const Duration(milliseconds: 450));
      await pumpUntil(
        tester,
        () => page.adapter
            .sent('GET', '/home/explore')
            .any((r) => r.uri.queryParameters['q'] == 'zzz'),
      );
      await tester.pumpAndSettle();
      expect(find.text(_en.discoveryMatchesSearchEmptyTitle), findsOneWidget);
      await tester.tap(find.text(_en.discoveryListClearSearch).last);
      await tester.pumpAndSettle();
      expect(_key('match-1'), findsOneWidget);
    });

    testWidgets('empty offers Liked You; error retries; loading shows '
        'skeletons', (tester) async {
      final gate = Completer<FakeResponse>();
      final page = await _pump(
        tester,
        _matches,
        setup: (a) => a.on('GET', '/home/explore', (_) => gate.future),
      );
      expect(find.byType(ProfileCardSkeleton), findsWidgets);
      gate.complete(const FakeResponse(500, '{"message":"boom"}'));
      await tester.pumpAndSettle();
      expect(find.text(_en.discoveryMatchesUnavailable), findsOneWidget);
      _exploreReply(page.adapter, []);
      await tester.tap(find.text(_en.commonActionRetry));
      await tester.pumpAndSettle();
      expect(find.text(_en.discoveryMatchesEmptyTitle), findsOneWidget);
      await tester.tap(find.text(_en.discoveryMatchesSeeLikedYou).last);
      await tester.pumpAndSettle();
      expect(find.text('page-likes'), findsOneWidget);
    });

    testWidgets('a member without a photo shows the initial', (tester) async {
      await _pump(tester, _matches, setup: (a) => _exploreReply(a, girls()));
      expect(
        find.descendant(of: _key('match-2'), matching: find.text('I')),
        findsOneWidget,
      );
    });
  });

  group('Likes', () {
    void likesReply(FakeHttpAdapter a, List<Map<String, Object?>> items) =>
        a.reply('GET', '/home/likes-received', 200, pageJson(items));

    testWidgets('a card opens the profile and keeps its reason and date', (
      tester,
    ) async {
      await _pump(
        tester,
        _likes,
        setup: (a) => likesReply(a, [
          likeJson(1, 'Mira', likedBack: true),
          likeJson(2, 'Isha'),
        ]),
      );
      expect(_key('like-1'), findsOneWidget);
      expect(find.textContaining('♥'), findsOneWidget);
      expect(find.textContaining('✦'), findsOneWidget);
      expect(find.textContaining('Pune'), findsNWidgets(2));
      // There is no heart or action on a liked-you card: the whole card
      // opens the profile.
      expect(find.byType(IconButton), findsNothing);
      await tester.tap(_key('like-2'));
      await tester.pumpAndSettle();
      expect(find.text('member-2'), findsOneWidget);
    });

    testWidgets('search sends q; an empty result offers to clear it', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        _likes,
        setup: (a) => a.on(
          'GET',
          '/home/likes-received',
          (request) => FakeResponse.json(
            200,
            pageJson(
              request.uri.queryParameters['q'] == 'zzz'
                  ? []
                  : [likeJson(1, 'Mira')],
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pump(const Duration(milliseconds: 450));
      await pumpUntil(
        tester,
        () => page.adapter
            .sent('GET', '/home/likes-received')
            .any((r) => r.uri.queryParameters['q'] == 'zzz'),
      );
      await tester.pumpAndSettle();
      expect(find.text(_en.discoveryLikesSearchEmptyTitle), findsOneWidget);
      expect(_key('like-1'), findsNothing);
    });

    testWidgets('loading, error and empty states render', (tester) async {
      final gate = Completer<FakeResponse>();
      final page = await _pump(
        tester,
        _likes,
        setup: (a) => a.on('GET', '/home/likes-received', (_) => gate.future),
      );
      expect(find.byType(ProfileCardSkeleton), findsWidgets);
      gate.complete(const FakeResponse(500, '{"message":"boom"}'));
      await tester.pumpAndSettle();
      expect(find.text(_en.discoveryLikesUnavailable), findsOneWidget);
      likesReply(page.adapter, []);
      await tester.tap(find.text(_en.commonActionRetry));
      await tester.pumpAndSettle();
      expect(find.text(_en.discoveryLikesEmptyTitle), findsOneWidget);
    });

    testWidgets('a member without a photo shows the initial', (tester) async {
      await _pump(
        tester,
        _likes,
        setup: (a) => likesReply(a, [likeJson(1, 'Mira')]),
      );
      expect(
        find.descendant(of: _key('like-1'), matching: find.text('M')),
        findsOneWidget,
      );
    });
  });

  group('Explore', () {
    testWidgets('a card opens the profile and shows the member actions', (
      tester,
    ) async {
      await _pump(
        tester,
        _explore,
        setup: (a) => _exploreReply(a, [
          memberJson(1, 'Mira', online: true),
          memberJson(2, 'Isha'),
        ]),
      );
      // The Online-now card: no details lines, a heart and the actions.
      expect(find.text('Designer'), findsNothing);
      expect(find.byKey(const ValueKey('online-like-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('online-chat-2')), findsOneWidget);
      await tester.tap(_key('explore-2'));
      await tester.pumpAndSettle();
      expect(find.text('member-2'), findsOneWidget);
    });

    testWidgets('search sends q and shows the matching tile', (tester) async {
      final page = await _pump(
        tester,
        _explore,
        setup: (a) => a.on(
          'GET',
          '/home/explore',
          (request) => FakeResponse.json(
            200,
            pageJson(
              request.uri.queryParameters['q'] == 'isha'
                  ? [memberJson(2, 'Isha')]
                  : [memberJson(1, 'Mira'), memberJson(2, 'Isha')],
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField).first, 'isha');
      await tester.pump(const Duration(milliseconds: 450));
      await pumpUntil(
        tester,
        () => page.adapter
            .sent('GET', '/home/explore')
            .any((r) => r.uri.queryParameters['q'] == 'isha'),
      );
      await tester.pumpAndSettle();
      expect(_key('explore-1'), findsNothing);
      expect(_key('explore-2'), findsOneWidget);
    });

    testWidgets('a tile without a photo shows the initial', (tester) async {
      await _pump(
        tester,
        _explore,
        setup: (a) => _exploreReply(a, [memberJson(1, 'Mira')]),
      );
      expect(
        find.descendant(of: _key('explore-1'), matching: find.text('M')),
        findsOneWidget,
      );
    });
  });

  group('listing matrix: no overflow at every phone width and text scale', () {
    final listings = <String, (Widget Function(DiscoveryKit), String, bool)>{
      'online': (_online, 'GET /home/explore', true),
      'explore': (_explore, 'GET /home/explore', true),
      'matches': (_matches, 'GET /home/explore', true),
      'likes': (_likes, 'GET /home/likes-received', false),
    };
    const long = 'Maximiliana Chakraborty-Venkataraghavan';
    for (final role in const ['boy', 'girl']) {
      for (final entry in listings.entries) {
        for (final width in const [320.0, 360.0, 390.0, 430.0]) {
          for (final scale in const [1.0, 1.3, 2.0]) {
            testWidgets('${entry.key} as $role at ${width.toInt()} x$scale', (
              tester,
            ) async {
              final memberRole = role == 'boy' ? 'girl' : 'boy';
              await _pump(
                tester,
                entry.value.$1,
                role: role,
                width: width,
                scale: scale,
                setup: (a) {
                  final members = [
                    for (var i = 1; i <= 4; i++)
                      memberJson(
                        i,
                        i.isEven ? long : 'Mira$i',
                        city: 'Thiruvananthapuram Municipal Corporation',
                        online: i != 3,
                        role: memberRole,
                        interestSent: i == 2 ? true : null,
                        liked: i == 1 ? true : null,
                      ),
                  ];
                  if (entry.key == 'likes') {
                    a.reply(
                      'GET',
                      '/home/likes-received',
                      200,
                      pageJson([
                        for (final m in members)
                          {
                            ...m,
                            'liked_you': true,
                            'interested_in_you': false,
                            'liked_back': m['id'] == 1,
                            'received_at': '2026-11-19T06:30:00+00:00',
                          },
                      ]),
                    );
                  } else {
                    _exploreReply(a, members);
                  }
                },
              );
              expect(tester.takeException(), isNull);
              expect(find.byType(ProfileCard), findsWidgets);
            });
          }
        }
      }
    }
  });
}
