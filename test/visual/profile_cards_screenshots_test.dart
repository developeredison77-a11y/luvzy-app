// Screenshot harness for every profile listing outside the Home strips (those
// are covered by home_screenshots_test.dart): Online now, Explore, Likes,
// Matches and its "You liked" tab, and the Calls page (call history) for
// boys and girls, plus the paged Explore footers. Skipped unless
// `--dart-define=LUVZY_SHOTS_DIR=<dir>` is given, then writes one PNG per
// scenario, width and scroll position into that directory:
//   cards-<page>-<state>-<width>-<part>.png
// `<page>` is online-boy, online-girl, explore, likes, matches,
// matches-liked, calls-boy or calls-girl. `<state>` is populated, loading,
// empty or error; `populated-ts2` is populated at text scale 2.0.
// Pagination shots (360 wide, scrolled to the end, part `bottom`) use the
// pages calls-history-boy, calls-history-girl (part `top`) and
// explore-<role>-more-loading, explore-<role>-more-error and
// explore-<role>-end-240, where `<role>` is the viewer (boy or girl). Members get
// generated portrait photos (test/helpers/fake_photos.dart); pass
// `--dart-define=LUVZY_SHOTS_PHOTOS=false` for initials only.
//
// It makes no assertions about looks; it records them, and writes any
// exception raised while rendering to `exceptions-cards.txt` next to the
// images ("none" when clean).
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/bloc/calls_event.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/pages/calls_page.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/modules/calls/call_alerts/presentation/bloc/call_alerts_bloc.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/bloc/calls_bloc.dart';
import 'package:luvzy_app/modules/discovery/domain/entities/explore.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_bloc.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_event.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_state.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/pages/explore_page.dart';
import 'package:luvzy_app/modules/discovery/likes/presentation/bloc/likes_event.dart';
import 'package:luvzy_app/modules/discovery/likes/presentation/pages/likes_page.dart';
import 'package:luvzy_app/modules/discovery/matches/presentation/pages/matches_page.dart';
import 'package:luvzy_app/modules/discovery/online/presentation/pages/online_page.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../fakes/calls/call_alerts_fakes.dart';
import '../fakes/calls/call_fakes.dart';
import '../fakes/calls/call_harness.dart';
import '../fakes/core/fake_http_adapter.dart';
import '../fakes/discovery/discovery_kit.dart';
import '../fakes/support/module_test_kit.dart';
import '../helpers/app_fonts.dart';
import '../helpers/fake_photos.dart';
import '../helpers/pump_app.dart';

const _shotsDir = String.fromEnvironment('LUVZY_SHOTS_DIR');
const _photos = bool.fromEnvironment('LUVZY_SHOTS_PHOTOS', defaultValue: true);
const _height = 844.0;
const _dpr = 2.0;

enum _State { populated, loading, empty, error }

enum _Part { top, full, bottom }

/// What a scenario needs while it runs: the state it shows and the requests
/// it holds back.
class _Ctx {
  _Ctx(this.state);

  final _State state;
  final gates = <Completer<FakeResponse>>[];

  Future<FakeResponse> hold() {
    final gate = Completer<FakeResponse>();
    gates.add(gate);
    return gate.future;
  }

  void release() {
    for (final gate in gates) {
      if (!gate.isCompleted) {
        gate.complete(FakeResponse.json(500, {'message': 'Boom.'}));
      }
    }
  }
}

/// Answers `GET [path]` per the scenario state: [populated] builds the full
/// answer, [empty] is the answer with nothing in it.
void _serve(
  FakeHttpAdapter adapter,
  _Ctx ctx,
  String path, {
  required Object? Function(RecordedRequest request) populated,
  required Object? empty,
}) => adapter.on('GET', path, (request) {
  switch (ctx.state) {
    case _State.populated:
      return FakeResponse.json(200, populated(request));
    case _State.empty:
      return FakeResponse.json(200, empty);
    case _State.error:
      return FakeResponse.json(500, {'message': 'Boom.'});
    case _State.loading:
      return ctx.hold();
  }
});

// ---- Realistic, varied fixtures -------------------------------------------

/// A member as explore, likes and the detail endpoint send it.
Map<String, Object?> _member(
  int id,
  String name, {
  int age = 26,
  String city = 'Pune',
  List<String> actions = const ['video', 'audio', 'chat'],
  String role = 'girl',
  bool online = true,
  bool? liked,
  bool? interestSent,
  bool verified = true,
  List<String> interests = const ['Music', 'Travel'],
}) {
  final json = memberJson(
    id,
    name,
    city: city,
    actions: actions,
    role: role,
    online: online,
    liked: liked,
    interestSent: interestSent,
  );
  json['age'] = age;
  json['verified'] = verified;
  json['interests'] = interests;
  if (_photos) json['photo'] = FakePhotos.url(id);
  return json;
}

Map<String, Object?> _like(
  int id,
  String name, {
  int age = 26,
  String city = 'Pune',
  bool likedYou = true,
  bool interestedInYou = false,
  bool likedBack = false,
  bool verified = true,
  bool online = false,
  String? receivedAt = '2026-11-19T06:30:00+00:00',
}) {
  final json = likeJson(
    id,
    name,
    likedYou: likedYou,
    interestedInYou: interestedInYou,
    likedBack: likedBack,
    receivedAt: receivedAt,
  );
  json['age'] = age;
  json['city'] = city;
  json['verified'] = verified;
  json['online'] = online;
  if (_photos) json['photo'] = FakePhotos.url(id);
  return json;
}

/// Girls online now, for a boy viewer: every mix of video, audio and chat.
List<Map<String, Object?>> _girlsOnline() => [
  _member(1, 'Mira', liked: false),
  _member(2, 'Isha', actions: ['chat'], age: 22, liked: true),
  _member(
    3,
    'Priyadarshini Venkataraghavan',
    age: 27,
    city: 'Thiruvananthapuram',
    actions: ['video', 'chat'],
    verified: false,
    liked: false,
  ),
  _member(4, 'Ananya', age: 24, liked: true),
  _member(5, 'Zoya', age: 23, actions: ['audio', 'chat'], liked: false),
  _member(6, 'Kavya Nair', age: 29, actions: ['video'], liked: false),
  _member(7, 'Ri', age: 19, city: 'Kochi', actions: [], verified: false),
  _member(
    8,
    'Aishwarya Rajagopalan',
    age: 31,
    city: 'Bengaluru',
    actions: ['video', 'audio'],
    liked: true,
  ),
  _member(9, 'Diya', age: 25, city: 'Goa', liked: false),
  _member(10, 'Tanvi', age: 28, actions: ['audio'], verified: false),
];

/// Boys online now, for a girl viewer, some already shown interest.
List<Map<String, Object?>> _boysOnline() => [
  _member(51, 'Arjun', role: 'boy', age: 28, interestSent: false),
  _member(
    52,
    'Rohan Deshpande-Kulkarni',
    role: 'boy',
    age: 31,
    city: 'Thiruvananthapuram',
    interestSent: true,
    verified: false,
  ),
  _member(53, 'Vikram', role: 'boy', age: 26, actions: ['chat']),
  _member(54, 'Kabir', role: 'boy', age: 24, interestSent: true),
  _member(55, 'Sid', role: 'boy', age: 22, city: 'Kochi', verified: false),
  _member(56, 'Aditya Raghunathan', role: 'boy', age: 35, interestSent: false),
];

/// Explore: online and offline mixed, cities and interests of every length.
List<Map<String, Object?>> _exploreMembers() => [
  _member(1, 'Mira', online: true),
  _member(2, 'Isha', city: 'Kochi', online: false, age: 22),
  _member(
    3,
    'Priyadarshini Venkataraghavan',
    age: 27,
    city: 'Thiruvananthapuram',
    online: true,
    verified: false,
    interests: ['Photography', 'Long distance running', 'Classical music'],
  ),
  _member(4, 'Kavya', online: false, age: 29, interests: ['Food']),
  _member(5, 'Diya', city: 'Goa', online: true, age: 25),
  _member(6, 'Ri', city: 'Delhi', online: false, age: 19, verified: false),
  _member(
    7,
    'Aishwarya Rajagopalan',
    age: 31,
    city: 'Bengaluru',
    online: true,
    interests: ['Art', 'Yoga'],
  ),
  _member(8, 'Tanvi', online: false, age: 28, city: 'Mumbai'),
  _member(9, 'Zoya', online: true, age: 23, city: 'Jaipur'),
  _member(10, 'Noor', online: false, age: 30, city: 'Hyderabad'),
  _member(11, 'Meera Subramaniam', online: true, age: 26, verified: false),
  _member(12, 'Anika', online: false, age: 24, city: 'Chandigarh'),
];

/// People who liked the viewer: every reason, long names, no date.
List<Map<String, Object?>> _likes() => [
  _like(21, 'Meera', interestedInYou: true, online: true),
  _like(22, 'Diya', city: 'Goa'),
  _like(23, 'Kavya', likedBack: true, age: 29),
  _like(
    24,
    'Samiksha Chakraborty',
    age: 27,
    city: 'Thiruvananthapuram',
    verified: false,
    receivedAt: null,
  ),
  _like(25, 'Ira', age: 23, likedYou: false, interestedInYou: true),
  _like(
    26,
    'Lakshmipriya Narayanan',
    age: 32,
    likedBack: true,
    interestedInYou: true,
    online: true,
  ),
  _like(27, 'Noor', age: 21, city: 'Kochi', verified: false),
  _like(28, 'Devika', age: 25, receivedAt: '2026-12-02T18:10:00+00:00'),
];

/// Mutual matches.
List<Map<String, Object?>> _mutual() => [
  _member(61, 'Kavya', liked: true, online: true),
  _member(
    62,
    'Samiksha Chakraborty',
    age: 27,
    city: 'Thiruvananthapuram',
    liked: true,
    verified: false,
  ),
  _member(63, 'Ira', age: 23, liked: true, online: false),
  _member(64, 'Diya', city: 'Goa', liked: true, online: true),
  _member(65, 'Lakshmipriya Narayanan', age: 32, liked: true),
  _member(66, 'Noor', age: 21, city: 'Kochi', liked: true, verified: false),
];

/// Everyone the viewer liked or showed interest in.
List<Map<String, Object?>> _likedByMe() => [
  _member(71, 'Mira', liked: true, online: true),
  _member(72, 'Isha', age: 22, city: 'Kochi', interestSent: true),
  _member(
    73,
    'Priyadarshini Venkataraghavan',
    age: 27,
    city: 'Thiruvananthapuram',
    liked: true,
    verified: false,
  ),
  _member(74, 'Zoya', age: 23, liked: true, online: true),
  _member(75, 'Tanvi', age: 28, interestSent: true, online: false),
  _member(76, 'Ri', age: 19, liked: true, verified: false),
];

/// A call log like the design: two answered calls and a missed one, dated
/// relative to now. Girls receive calls, boys place them.
Map<String, Object?> _callsHistory({required String role}) {
  final direction = role == 'girl' ? 'incoming' : 'outgoing';
  final now = DateTime.now();
  final yesterday = now.subtract(const Duration(days: 1));
  Map<String, Object?> call(int id, String name, DateTime at, {int? talked}) {
    final json = callJson(
      id: id,
      status: talked == null ? 'missed' : 'ended',
      direction: direction,
      duration: talked ?? 0,
    );
    json['peer'] = {
      'id': id,
      'name': name,
      'age': 24,
      'photo': _photos ? FakePhotos.url(id) : null,
      'role': role == 'girl' ? 'boy' : 'girl',
    };
    json['created_at'] = at.toUtc().toIso8601String();
    if (talked != null) {
      json['answered_at'] = at
          .add(const Duration(seconds: 5))
          .toUtc()
          .toIso8601String();
    }
    return json;
  }

  return {
    'data': [
      call(11, 'Ananya', now.subtract(const Duration(hours: 2)), talked: 135),
      call(
        12,
        'Meera',
        DateTime(yesterday.year, yesterday.month, yesterday.day, 20, 45),
        talked: 90,
      ),
      call(
        13,
        'Kavya',
        DateTime(yesterday.year, yesterday.month, yesterday.day, 18, 20),
      ),
    ],
    'meta': {'current_page': 1, 'last_page': 1},
  };
}

// ---- Pages ------------------------------------------------------------------

/// Pumps a page and returns the type of its widget, to find its scroll view.
typedef _Pump = Future<Type> Function(WidgetTester tester, _Ctx ctx);

class _Page {
  const _Page(this.name, this.pump);

  final String name;
  final _Pump pump;
}

/// A discovery [page] on a routed app over a fake server. [serve] sets the
/// server's answers; the viewer is a [role] account.
Future<Type> _pumpDiscovery(
  WidgetTester tester,
  _Ctx ctx, {
  required String role,
  required String route,
  required void Function(ModuleTestKit kit) serve,
  required Widget Function(DiscoveryKit discovery) page,
  required Type type,
}) async {
  final kit = ModuleTestKit();
  final discovery = DiscoveryKit(kit, role: role);
  serve(kit);
  addTearDown(() async {
    await discovery.dispose();
    await kit.dispose();
  });
  await pumpRouted(
    tester,
    mediaAuth: discovery.mediaAuth,
    initial: route,
    routes: [
      GoRoute(
        path: route,
        builder: (context, state) => Scaffold(body: page(discovery)),
      ),
      stubRoute(AppRoutes.explore, 'page-explore'),
      stubRoute(AppRoutes.memberProfile, 'page-member'),
    ],
  );
  return type;
}

void _serveMembers(
  ModuleTestKit kit,
  _Ctx ctx,
  List<Map<String, Object?>> Function() members,
) => _serve(
  kit.adapter,
  ctx,
  '/home/explore',
  populated: (_) => pageJson(members()),
  empty: pageJson(const []),
);

final _pages = <_Page>[
  _Page(
    'online-boy',
    (tester, ctx) => _pumpDiscovery(
      tester,
      ctx,
      role: 'boy',
      route: AppRoutes.online,
      serve: (kit) => _serveMembers(kit, ctx, _girlsOnline),
      page: (discovery) => BlocProvider(
        create: (_) =>
            discovery.exploreBloc(ExploreScope.onlineNow)
              ..add(const ExploreStarted()),
        child: const OnlinePage(),
      ),
      type: OnlinePage,
    ),
  ),
  _Page(
    'online-girl',
    (tester, ctx) => _pumpDiscovery(
      tester,
      ctx,
      role: 'girl',
      route: AppRoutes.online,
      serve: (kit) => _serveMembers(kit, ctx, _boysOnline),
      page: (discovery) => BlocProvider(
        create: (_) =>
            discovery.exploreBloc(ExploreScope.onlineNow)
              ..add(const ExploreStarted()),
        child: const OnlinePage(),
      ),
      type: OnlinePage,
    ),
  ),
  _Page(
    'explore',
    (tester, ctx) => _pumpDiscovery(
      tester,
      ctx,
      role: 'boy',
      route: AppRoutes.explore,
      serve: (kit) => _serveMembers(kit, ctx, _exploreMembers),
      page: (discovery) => BlocProvider(
        create: (_) => discovery.exploreBloc()..add(const ExploreStarted()),
        child: const ExplorePage(),
      ),
      type: ExplorePage,
    ),
  ),
  // Explore with every filter on: chips, Clear All, Online switch, badge.
  for (final role in const ['boy', 'girl'])
    _Page(
      'explore-filtered-$role',
      (tester, ctx) => _pumpDiscovery(
        tester,
        ctx,
        role: role,
        route: AppRoutes.explore,
        serve: (kit) => _serveMembers(kit, ctx, _exploreMembers),
        page: (discovery) => BlocProvider(
          create: (_) => discovery.exploreBloc()
            ..add(const ExploreStarted())
            ..add(
              const ExploreFiltersChanged(
                ExploreFilters(
                  city: 'Kozhikode',
                  interest: 'Music',
                  ageRange: '18-24',
                  actions: ['video'],
                  sort: ExploreSort.recent,
                ),
              ),
            )
            ..add(const ExploreScopeChanged(ExploreScope.online)),
          child: const ExplorePage(),
        ),
        type: ExplorePage,
      ),
    ),
  _Page(
    'likes',
    (tester, ctx) => _pumpDiscovery(
      tester,
      ctx,
      role: 'boy',
      route: AppRoutes.likes,
      serve: (kit) => _serve(
        kit.adapter,
        ctx,
        '/home/likes-received',
        populated: (_) => pageJson(_likes()),
        empty: pageJson(const []),
      ),
      page: (discovery) => BlocProvider(
        create: (_) => discovery.likesBloc()..add(const LikesStarted()),
        child: const LikesPage(),
      ),
      type: LikesPage,
    ),
  ),
  for (final liked in const [false, true])
    _Page(liked ? 'matches-liked' : 'matches', (tester, ctx) async {
      final type = await _pumpDiscovery(
        tester,
        ctx,
        role: 'boy',
        route: AppRoutes.matches,
        serve: (kit) => _serve(
          kit.adapter,
          ctx,
          '/home/explore',
          populated: (request) {
            final mutual = request.uri.queryParameters['mutual_only'] == '1';
            return pageJson(mutual ? _mutual() : _likedByMe());
          },
          empty: pageJson(const []),
        ),
        page: (discovery) => MatchesPage(createBloc: discovery.exploreBloc),
        type: MatchesPage,
      );
      if (liked) {
        await tester.tap(find.text(appText.discoveryMatchesTabLiked));
        await tester.pumpAndSettle();
      }
      return type;
    }),
  _Page('calls-boy', (tester, ctx) => _pumpCalls(tester, ctx, role: 'boy')),
  _Page('calls-girl', (tester, ctx) => _pumpCalls(tester, ctx, role: 'girl')),
];

/// Pagination pages: the Calls history, and Explore with the footer states.
final _pagingPages = <_Page>[
  _Page(
    'calls-history-boy',
    (tester, ctx) => _pumpCalls(tester, ctx, role: 'boy'),
  ),
  _Page(
    'calls-history-girl',
    (tester, ctx) => _pumpCalls(tester, ctx, role: 'girl'),
  ),
  for (final role in const ['boy', 'girl']) ...[
    _Page(
      'explore-$role-more-loading',
      (tester, ctx) => _pumpPagedExplore(tester, ctx, role, _Paging.loading),
    ),
    _Page(
      'explore-$role-more-error',
      (tester, ctx) => _pumpPagedExplore(tester, ctx, role, _Paging.error),
    ),
    _Page(
      'explore-$role-end-240',
      (tester, ctx) => _pumpPagedExplore(tester, ctx, role, _Paging.end),
    ),
  ],
];

enum _Paging { loading, error, end }

const _pagedPerPage = 24;
const _pagedTotal = 240;

/// Explore over a dataset of [_pagedTotal] members, [_pagedPerPage] a page.
/// [_Paging.loading] holds page 2 back, [_Paging.error] fails it, and
/// [_Paging.end] serves every page. Each scrolls to the end first, so the
/// footer is in view; [_Paging.end] also checks no member repeats and no
/// footer remains after the last page.
Future<Type> _pumpPagedExplore(
  WidgetTester tester,
  _Ctx ctx,
  String viewer,
  _Paging mode,
) async {
  final peerRole = viewer == 'boy' ? 'girl' : 'boy';
  final pagesAsked = <int>[];
  final type = await _pumpDiscovery(
    tester,
    ctx,
    role: viewer,
    route: AppRoutes.explore,
    serve: (kit) => kit.adapter.on('GET', '/home/explore', (request) {
      final page = int.parse(request.uri.queryParameters['page'] ?? '1');
      pagesAsked.add(page);
      if (page >= 2 && mode == _Paging.loading) return ctx.hold();
      if (page >= 2 && mode == _Paging.error) {
        return FakeResponse.json(500, {'message': 'Boom.'});
      }
      final first = (page - 1) * _pagedPerPage;
      final members = [
        for (var id = first + 1; id <= first + _pagedPerPage; id++)
          if (id <= _pagedTotal)
            _member(
              id,
              'Member $id',
              role: peerRole,
              age: 20 + id % 15,
              online: id.isEven,
            ),
      ];
      return FakeResponse.json(
        200,
        pageJson(
          members,
          page: page,
          last: _pagedTotal ~/ _pagedPerPage,
          total: _pagedTotal,
        ),
      );
    }),
    page: (discovery) => BlocProvider(
      create: (_) => discovery.exploreBloc()..add(const ExploreStarted()),
      child: const ExplorePage(),
    ),
    type: ExplorePage,
  );
  await tester.pumpAndSettle();

  // Drag to the end until the list stops growing or the pages run out.
  for (var i = 0; i < 40; i++) {
    final scroll = _pageScroll(tester, type)!;
    scroll.position.jumpTo(scroll.position.maxScrollExtent);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    if (mode != _Paging.end && pagesAsked.contains(2)) break;
    if (mode == _Paging.end && pagesAsked.length >= 10) break;
  }
  await tester.pumpAndSettle();

  if (mode == _Paging.end) {
    final scroll = _pageScroll(tester, type)!;
    scroll.position.jumpTo(scroll.position.maxScrollExtent);
    await tester.pumpAndSettle();
    final state =
        tester.element(find.byType(ExplorePage)).read<ExploreBloc>().state
            as ExploreLoaded;
    final ids = state.items.map((m) => m.id).toList();
    expect(ids, hasLength(_pagedTotal));
    expect(ids.toSet(), hasLength(_pagedTotal));
    expect(state.hasMore, isFalse);
    expect(pagesAsked, [for (var p = 1; p <= 10; p++) p]);
    expect(find.text(appText.discoveryListTryAgain), findsNothing);
    expect(
      find.text(appText.discoveryListShowing(_pagedTotal, _pagedTotal)),
      findsNothing,
    );
  }
  return type;
}

/// The Calls page: a boy sees the random-call card, a girl the receive note,
/// both above the call history.
Future<Type> _pumpCalls(
  WidgetTester tester,
  _Ctx ctx, {
  required String role,
}) async {
  final api = GatedHttpAdapter();
  _serve(
    api,
    ctx,
    '/calls',
    populated: (_) => _callsHistory(role: role),
    empty: {
      'data': const [],
      'meta': {'current_page': 1, 'last_page': 1},
    },
  );
  final calls = CallHarness(adapter: api, role: role);
  final bloc = callsBlocFor(calls.repository)..add(const CallsStarted());

  addTearDown(() async {
    unawaited(bloc.close());
    await calls.close(tester);
  });
  await pumpApp(
    tester,
    const CallsPage(),
    providers: [
      BlocProvider<CallsBloc>.value(value: bloc),
      BlocProvider<ActiveCallBloc>.value(value: calls.bloc),
      BlocProvider<CallAlertsBloc>.value(
        value: CallAlertsRig(calls.repository).bloc,
      ),
    ],
  );
  await tester.pumpAndSettle();
  return CallsPage;
}

class _Scenario {
  const _Scenario(
    this.page,
    this.state,
    this.name, {
    this.widths = const [390],
    this.parts = const [_Part.top],
    this.textScale = 1.0,
  });

  final _Page page;
  final _State state;

  /// The state part of file names.
  final String name;
  final List<double> widths;
  final List<_Part> parts;
  final double textScale;
}

final _scenarios = <_Scenario>[
  for (final page in _pages) ...[
    _Scenario(
      page,
      _State.populated,
      'populated',
      widths: const [320, 360, 390, 430],
      parts: const [_Part.top, _Part.full],
    ),
    _Scenario(
      page,
      _State.populated,
      'populated-ts2',
      parts: const [_Part.top, _Part.full],
      textScale: 2.0,
    ),
    _Scenario(page, _State.loading, 'loading'),
    _Scenario(page, _State.empty, 'empty'),
    _Scenario(page, _State.error, 'error'),
  ],
  for (final page in _pagingPages)
    _Scenario(
      page,
      _State.populated,
      'populated',
      widths: const [360],
      parts: [page.name.startsWith('calls') ? _Part.top : _Part.bottom],
    ),
];

// ---- Running ---------------------------------------------------------------

/// Writes each captured image into [dir] under the name the test asks for.
class _ShotWriter extends GoldenFileComparator {
  _ShotWriter(this.dir);

  final String dir;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    await update(golden, imageBytes);
    return true;
  }

  @override
  Future<void> update(Uri golden, Uint8List imageBytes) async {
    final file = File('$dir/${golden.pathSegments.last}');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(imageBytes);
  }
}

final _exceptions = <String>[];

ScrollableState? _pageScroll(WidgetTester tester, Type page) {
  final scrollables = find.descendant(
    of: find.byType(page),
    matching: find.byType(Scrollable),
  );
  for (var i = 0; i < scrollables.evaluate().length; i++) {
    final state = tester.state<ScrollableState>(scrollables.at(i));
    if (state.axisDirection == AxisDirection.down) return state;
  }
  return null;
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pumpAndSettle();
  if (_photos) await FakePhotos.settle(tester);
}

Future<void> _shoot(WidgetTester tester, String name) async {
  await expectLater(find.byType(MaterialApp), matchesGoldenFile(name));
  final error = tester.takeException();
  if (error != null) _exceptions.add('$name: $error');
}

Future<void> _run(WidgetTester tester, _Scenario scenario, double width) async {
  tester.view.physicalSize = Size(width * _dpr, _height * _dpr);
  tester.view.devicePixelRatio = _dpr;
  addTearDown(tester.view.reset);
  if (scenario.textScale != 1.0) {
    tester.platformDispatcher.textScaleFactorTestValue = scenario.textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  final ctx = _Ctx(scenario.state);
  addTearDown(() {
    AppToast.dismiss();
    ctx.release();
  });
  final base = 'cards-${scenario.page.name}-${scenario.name}-${width.toInt()}';

  // The logo and other asset images decode on the real clock.
  final type = await scenario.page.pump(tester, ctx);
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 100)),
  );
  await _settle(tester);
  final early = tester.takeException();
  if (early != null) _exceptions.add('$base-pump: $early');

  final scroll = _pageScroll(tester, type);
  final max = scroll == null ? 0.0 : scroll.position.maxScrollExtent;
  for (final part in scenario.parts) {
    switch (part) {
      case _Part.top:
        scroll?.position.jumpTo(0);
      case _Part.full:
        if (max <= 0) continue;
        scroll!.position.jumpTo(0);
        tester.view.physicalSize = Size(width * _dpr, (_height + max) * _dpr);
      case _Part.bottom:
        scroll?.position.jumpTo(max);
    }
    await _settle(tester);
    await _shoot(tester, '$base-${part.name}.png');
  }

  // Release held requests so no request timeout outlives the test.
  ctx.release();
  await tester.pumpAndSettle();
  await tester.pumpWidget(const SizedBox());
  tester.takeException();
}

void main() {
  if (_shotsDir.isEmpty) {
    test(
      'profile card screenshots',
      () {},
      skip: 'set --dart-define=LUVZY_SHOTS_DIR=<dir> to capture',
    );
    return;
  }

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // Real glows in the shots (the test binding turns shadows off).
    if (_photos) FakePhotos.install();
    await loadAppFonts();
    // No "DEBUG" corner ribbon in the images.
    WidgetsApp.debugAllowBannerOverride = false;
    goldenFileComparator = _ShotWriter(_shotsDir);
  });

  tearDownAll(() async {
    final file = File('$_shotsDir/exceptions-cards.txt');
    await file.parent.create(recursive: true);
    await file.writeAsString(
      _exceptions.isEmpty ? 'none\n' : '${_exceptions.join('\n---\n')}\n',
    );
  });

  for (final scenario in _scenarios) {
    for (final width in scenario.widths) {
      testWidgets('${scenario.page.name} ${scenario.name} ${width.toInt()}', (
        tester,
      ) async {
        // Real (blurred) shadows so glows look as on a device; restored
        // before the test ends, as the binding requires.
        debugDisableShadows = false;
        try {
          await _run(tester, scenario, width);
        } finally {
          debugDisableShadows = true;
        }
      });
    }
  }
}
