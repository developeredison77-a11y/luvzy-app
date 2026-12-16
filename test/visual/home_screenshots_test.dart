// Screenshot harness for the Home page. Skipped unless
// `--dart-define=LUVZY_SHOTS_DIR=<dir>` is given, then writes one PNG per
// scenario, width and scroll position into that directory:
//   <role>-<route>-<state>-<width>-<part>.png
// It makes no assertions about looks; it only records them, and writes any
// exception raised while rendering to `exceptions.txt` next to the images.
// Members get generated portrait photos (test/helpers/fake_photos.dart) so
// face framing can be judged; pass `--dart-define=LUVZY_SHOTS_PHOTOS=false`
// for the older initials-only look. State names ending in `-ts2` are taken
// at text scale 2.0.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_bloc.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_event.dart';
import 'package:luvzy_app/modules/home/home/presentation/pages/home_page.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/home_skeleton_hint.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/bloc/shell_bloc.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/bloc/shell_event.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/pages/shell_page.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_bloc.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_event.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../fakes/calls/call_harness.dart';
import '../fakes/core/fake_http_adapter.dart';
import '../fakes/discovery/discovery_kit.dart';
import '../fakes/home/home_kit.dart';
import '../fakes/stories/stories_kit.dart';
import '../fakes/support/module_test_kit.dart';
import '../helpers/app_fonts.dart';
import '../helpers/fake_photos.dart';

const _shotsDir = String.fromEnvironment('LUVZY_SHOTS_DIR');
const _photos = bool.fromEnvironment('LUVZY_SHOTS_PHOTOS', defaultValue: true);
const _height = 844.0;
const _dpr = 2.0;

/// Where a shot is taken: the top of the page, the middle and the end of
/// the scroll, and one tall capture of the whole page.
enum _Part { top, mid, end, full }

typedef _Setup =
    void Function(
      HomeKit home,
      ModuleTestKit kit,
      List<Completer<FakeResponse>> gates,
    );

class _Scenario {
  const _Scenario({
    required this.role,
    required this.route,
    required this.state,
    required this.widths,
    required this.parts,
    this.setup,
    this.textScale = 1.0,
  });

  final String role;

  /// The page shot, `home`.
  final String route;
  final String state;
  final List<double> widths;
  final List<_Part> parts;
  final _Setup? setup;
  final double textScale;
}

const _allWidths = [320.0, 360.0, 390.0, 430.0];
const _oneWidth = [390.0];
const _cardWidths = [320.0, 390.0, 430.0];
const _allParts = [_Part.top, _Part.mid, _Part.end, _Part.full];
const _someParts = [_Part.top, _Part.full];

/// [json] with a fake photo URL for [seed] when photos are on.
Map<String, Object?> _photo(Map<String, Object?> json, int seed) {
  if (_photos) json['photo'] = FakePhotos.url(seed);
  return json;
}

void _populate(HomeKit home) {
  home.active = [
    _photo(activeJson('k1', id: 9, name: 'Ananya', age: 24), 9),
    _photo(activeJson('k2', id: 10, name: 'Mira', age: 26), 10),
    _photo(activeJson('k3', id: 11, name: 'Zoya', age: 23, liked: true), 11),
  ];
  home.online = 12;
  home.featured = _photo(featuredJson(), 5);
  home.roleOfFeatured = 'girl';
  home.likes = [
    _photo(likeJson(21, 'Meera', interestedInYou: true), 21),
    _photo(likeJson(22, 'Diya'), 22),
    _photo(likeJson(23, 'Kavya', likedBack: true), 23),
  ];
  home.likesTotal = 3;
  home.stories.replyStories(
    feed: [
      storyJson(11, 9, 'Ananya', caption: 'Golden hour'),
      storyJson(12, 10, 'Mira', viewed: true, following: true),
      storyJson(13, 11, 'Zoya'),
    ],
    mine: [storyJson(14, 1, 'Asha', mine: true)],
  );
}

/// More, and more varied, members than [_populate]: long names, missing
/// verification, liked and not, every mix of video, audio and chat.
void _varied(HomeKit home) {
  home.active = [
    _photo(
      activeJson('v1', id: 31, name: 'Priyadarshini Venkataraghavan', age: 27),
      31,
    ),
    _photo(
      activeJson(
        'v2',
        id: 32,
        name: 'Isha',
        age: 22,
        audio: false,
        chat: false,
        verified: false,
      ),
      32,
    ),
    _photo(
      activeJson(
        'v3',
        id: 33,
        name: 'Tanvi',
        age: 29,
        video: false,
        liked: true,
      ),
      33,
    ),
    _photo(
      activeJson(
        'v4',
        id: 34,
        name: 'Aishwarya Rajagopalan',
        age: 31,
        video: false,
        audio: false,
        verified: false,
        liked: true,
      ),
      34,
    ),
    _photo(activeJson('v5', id: 35, name: 'Ri', age: 19, paid: false), 35),
  ];
  home.online = 48;
  home.featured = _photo(featuredJson(name: 'Riya Sharma-Menon'), 5);
  home.roleOfFeatured = 'girl';
  home.likes = [
    _photo(likeJson(41, 'Samiksha Chakraborty', interestedInYou: true), 41),
    _photo(likeJson(42, 'Ira', likedBack: true), 42),
    _photo(likeJson(43, 'Devika', receivedAt: null), 43),
    _photo(likeJson(44, 'Lakshmipriya Narayanan', interestedInYou: true), 44),
    _photo(likeJson(45, 'Noor'), 45),
  ];
  home.likesTotal = 12;
  home.stories.replyStories(
    feed: [
      storyJson(11, 31, 'Priyadarshini'),
      storyJson(12, 32, 'Isha', viewed: true),
    ],
  );
}

void _empty(
  HomeKit home,
  ModuleTestKit kit,
  List<Completer<FakeResponse>> gates,
) {
  home.active = [];
  home.online = 0;
  home.likes = [];
  home.likesTotal = 0;
  home.featured = null;
  home.stories.replyStories(feed: []);
}

void _loading(
  HomeKit home,
  ModuleTestKit kit,
  List<Completer<FakeResponse>> gates,
) {
  for (final path in const [
    '/home/active-profiles',
    '/home/likes-received',
    '/home/stories',
    '/spotlight/current',
    '/spotlight',
  ]) {
    final gate = Completer<FakeResponse>();
    gates.add(gate);
    kit.adapter.on('GET', path, (_) => gate.future);
  }
}

/// The page before the member's profile arrives (the skeleton, with the
/// shell's bone placeholders): `/auth/me` and every section are held.
void _skeleton(
  HomeKit home,
  ModuleTestKit kit,
  List<Completer<FakeResponse>> gates,
) {
  _loading(home, kit, gates);
  for (final path in const ['/auth/me', '/chat/unread-count']) {
    final gate = Completer<FakeResponse>();
    gates.add(gate);
    kit.adapter.on('GET', path, (_) => gate.future);
  }
}

void _failing(
  HomeKit home,
  ModuleTestKit kit,
  List<Completer<FakeResponse>> gates,
) {
  home.failActive = FakeResponse.json(500, {'message': 'Boom.'});
  home.failLikes = FakeResponse.json(500, {'message': 'Boom.'});
  home.failFeatured = true;
  home.failSettings = true;
  kit.adapter.reply('GET', '/home/stories', 500, {'message': 'Boom.'});
}

final _scenarios = <_Scenario>[
  // The profile still loading: the skeleton page in the shell's frame.
  for (final role in const ['boy', 'girl']) ...[
    _Scenario(
      role: role,
      route: 'home',
      state: 'skeleton',
      widths: _cardWidths,
      parts: _someParts,
      setup: _skeleton,
    ),
    _Scenario(
      role: role,
      route: 'home',
      state: 'skeleton-ts2',
      widths: _oneWidth,
      parts: _someParts,
      textScale: 2.0,
      setup: _skeleton,
    ),
  ],
  _Scenario(
    role: 'boy',
    route: 'home',
    state: 'populated',
    widths: _allWidths,
    parts: _allParts,
    setup: (home, kit, gates) => _populate(home),
  ),
  _Scenario(
    role: 'boy',
    route: 'home',
    state: 'empty',
    widths: _allWidths,
    parts: _allParts,
    setup: (home, kit, gates) {
      home.active = [];
      home.online = 0;
      home.likes = [];
      home.likesTotal = 0;
      home.featured = null;
      home.stories.replyStories(feed: []);
    },
  ),
  _Scenario(
    role: 'boy',
    route: 'home',
    state: 'loading',
    widths: _oneWidth,
    parts: _someParts,
    setup: (home, kit, gates) {
      for (final path in const [
        '/home/active-profiles',
        '/home/likes-received',
        '/home/stories',
        '/spotlight/current',
        '/spotlight',
      ]) {
        final gate = Completer<FakeResponse>();
        gates.add(gate);
        kit.adapter.on('GET', path, (_) => gate.future);
      }
    },
  ),
  _Scenario(
    role: 'boy',
    route: 'home',
    state: 'error',
    widths: _oneWidth,
    parts: _someParts,
    setup: (home, kit, gates) {
      home.failActive = FakeResponse.json(500, {'message': 'Boom.'});
      home.failLikes = FakeResponse.json(500, {'message': 'Boom.'});
      home.failFeatured = true;
      home.failSettings = true;
      kit.adapter.reply('GET', '/home/stories', 500, {'message': 'Boom.'});
    },
  ),
  _Scenario(
    role: 'girl',
    route: 'home',
    state: 'populated',
    widths: _oneWidth,
    parts: _someParts,
    setup: (home, kit, gates) => _populate(home),
  ),
  // Added for the profile card redesign. New names only; the scenarios above
  // keep theirs so earlier shots still line up.
  for (final role in const ['boy', 'girl']) ...[
    _Scenario(
      role: role,
      route: 'home',
      state: 'varied',
      widths: _cardWidths,
      parts: _someParts,
      setup: (home, kit, gates) => _varied(home),
    ),
    _Scenario(
      role: role,
      route: 'home',
      state: 'populated-ts2',
      widths: _oneWidth,
      parts: _someParts,
      textScale: 2.0,
      setup: (home, kit, gates) => _populate(home),
    ),
  ],
  for (final width in const [320.0, 430.0])
    _Scenario(
      role: 'girl',
      route: 'home',
      state: 'populated',
      widths: [width],
      parts: _someParts,
      setup: (home, kit, gates) => _populate(home),
    ),
  _Scenario(
    role: 'girl',
    route: 'home',
    state: 'empty',
    widths: _oneWidth,
    parts: _someParts,
    setup: _empty,
  ),
  _Scenario(
    role: 'girl',
    route: 'home',
    state: 'loading',
    widths: _oneWidth,
    parts: _someParts,
    setup: _loading,
  ),
  _Scenario(
    role: 'girl',
    route: 'home',
    state: 'error',
    widths: _oneWidth,
    parts: _someParts,
    setup: _failing,
  ),
];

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

ScrollableState _pageScroll(WidgetTester tester, Type page) {
  final scrollables = find.descendant(
    of: find.byType(page),
    matching: find.byType(Scrollable),
  );
  for (var i = 0; i < scrollables.evaluate().length; i++) {
    final state = tester.state<ScrollableState>(scrollables.at(i));
    if (state.axisDirection == AxisDirection.down) return state;
  }
  throw StateError('no vertical scrollable in $page');
}

Future<void> _shoot(WidgetTester tester, String name) async {
  await expectLater(find.byType(MaterialApp), matchesGoldenFile(name));
  final error = tester.takeException();
  if (error != null) _exceptions.add('$name: $error');
}

Future<void> _runScenario(
  WidgetTester tester,
  _Scenario scenario,
  double width,
) async {
  tester.view.physicalSize = Size(width * _dpr, _height * _dpr);
  tester.view.devicePixelRatio = _dpr;
  addTearDown(tester.view.reset);
  if (scenario.textScale != 1.0) {
    tester.platformDispatcher.textScaleFactorTestValue = scenario.textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  final kit = ModuleTestKit();
  // The discovery kit first: the home kit's account answer must win.
  final discovery = DiscoveryKit(kit, role: scenario.role);
  final home = HomeKit(kit, role: scenario.role);
  final gates = <Completer<FakeResponse>>[];
  scenario.setup?.call(home, kit, gates);
  final calls = CallHarness(role: scenario.role);
  final shellBloc = home.shell.bloc()..add(const ShellStarted());
  final homeBloc = home.homeBloc()..add(const HomeStarted());
  final railBloc = home.railBloc()..add(const StoriesRailStarted());
  addTearDown(() async {
    for (final gate in gates) {
      if (!gate.isCompleted) {
        gate.complete(FakeResponse.json(500, {'message': 'Boom.'}));
      }
    }
    AppToast.dismiss();
    unawaited(shellBloc.close());
    unawaited(homeBloc.close());
    unawaited(railBloc.close());
    await calls.close(tester);
    await home.dispose();
    await discovery.dispose();
    await kit.dispose();
  });

  final base =
      '${scenario.role}-${scenario.route}-${scenario.state}-${width.toInt()}';
  await pumpRouted(
    tester,
    mediaAuth: home.mediaAuth,
    initial: AppRoutes.home,
    routes: [
      ShellRoute(
        builder: (context, state, child) => MultiBlocProvider(
          providers: [
            BlocProvider<ShellBloc>.value(value: shellBloc),
            BlocProvider<ActiveCallBloc>.value(value: calls.bloc),
          ],
          child: ShellPage(
            location: state.uri.path,
            roleHint: scenario.role,
            child: child,
          ),
        ),
        routes: [
          GoRoute(
            path: AppRoutes.home,
            builder: (context, state) => MultiBlocProvider(
              providers: [
                BlocProvider<HomeBloc>.value(value: homeBloc),
                BlocProvider<StoriesRailBloc>.value(value: railBloc),
              ],
              child: HomePage(
                skeletonHint: HomeSkeletonHint(
                  role: scenario.role,
                  firstName: 'Asha',
                ),
              ),
            ),
          ),
          stubRoute(AppRoutes.calls, 'page-calls'),
          stubRoute(AppRoutes.chats, 'page-chats'),
        ],
      ),
    ],
  );
  // Let the logo and any other asset image decode on the real clock.
  await tester.runAsync(() async {
    final context = tester.element(find.byType(Scaffold).first);
    await precacheImage(
      const AssetImage('assets/images/luvzy_logo.webp'),
      context,
    );
    await Future<void>.delayed(const Duration(milliseconds: 150));
  });
  await tester.pumpAndSettle();
  if (_photos) await FakePhotos.settle(tester);
  final early = tester.takeException();
  if (early != null) _exceptions.add('$base-pump: $early');

  final scroll = _pageScroll(tester, HomePage);
  final max = scroll.position.maxScrollExtent;
  for (final part in scenario.parts) {
    switch (part) {
      case _Part.top:
        scroll.position.jumpTo(0);
      case _Part.mid:
        if (max <= 0) continue;
        scroll.position.jumpTo(max / 2);
      case _Part.end:
        if (max <= 0) continue;
        scroll.position.jumpTo(max);
      case _Part.full:
        scroll.position.jumpTo(0);
        tester.view.physicalSize = Size(width * _dpr, (_height + max) * _dpr);
    }
    await tester.pumpAndSettle();
    if (_photos) await FakePhotos.settle(tester);
    await _shoot(tester, '$base-${part.name}.png');
  }

  // Release the held requests so no request timeout outlives the test.
  for (final gate in gates) {
    if (!gate.isCompleted) {
      gate.complete(FakeResponse.json(500, {'message': 'Boom.'}));
    }
  }
  await tester.pumpAndSettle();
  await tester.pumpWidget(const SizedBox());
  tester.takeException();
}

void main() {
  if (_shotsDir.isEmpty) {
    test(
      'home screenshots',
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
    final file = File('$_shotsDir/exceptions.txt');
    await file.parent.create(recursive: true);
    await file.writeAsString(
      _exceptions.isEmpty ? 'none\n' : '${_exceptions.join('\n---\n')}\n',
    );
  });

  for (final scenario in _scenarios) {
    for (final width in scenario.widths) {
      testWidgets(
        '${scenario.role} ${scenario.route} ${scenario.state} ${width.toInt()}',
        (tester) async {
          // Real (blurred) shadows so glows look as on a device; restored
          // before the test ends, as the binding requires.
          debugDisableShadows = false;
          try {
            await _runScenario(tester, scenario, width);
          } finally {
            debugDisableShadows = true;
          }
        },
      );
    }
  }
}
