// Screenshot harness for the Home-area loading skeletons: a skeleton must be
// the page's real layout, so for every screen this writes it in its loading
// state and in its loaded state:
//   <screen>-loading.png and <screen>-loaded.png
// (360x800 dp at device pixel ratio 2 unless the entry asks for a taller
// view). The loading bones must sit exactly where the loaded content is.
//
// Skipped unless `--dart-define=LUVZY_SHOTS_DIR=<dir>` is given. It makes no
// assertions about looks; exceptions raised while rendering go to
// `exceptions.txt` next to the images. Loaded members get generated portrait
// photos (test/helpers/fake_photos.dart); the skeleton never has photos.
//
// Same pattern as skeleton_screenshots_test.dart, for Home (boy and girl),
// the stories rail and the Explore header.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_event.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/pages/explore_page.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_bloc.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_event.dart';
import 'package:luvzy_app/modules/home/home/presentation/pages/home_page.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/home_skeleton_hint.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_bloc.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_event.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/widgets/stories_rail.dart';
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
const _width = 360.0;
const _defaultHeight = 800.0;
const _dpr = 2.0;

/// What a screen needs to be shot: the fake API of one state and the page.
class _Env {
  _Env(
    this.kit,
    this.discovery,
    this.home,
    this.calls, {
    required this.loading,
  });

  final ModuleTestKit kit;
  final DiscoveryKit discovery;
  final HomeKit home;
  final CallHarness calls;

  /// True for the loading shot: [hold]-ed requests are held.
  final bool loading;
  final gates = <Completer<FakeResponse>>[];

  /// Holds `GET [path]` for the whole loading shot (the loaded shot keeps
  /// the kit's own answer).
  void hold(String path) {
    if (!loading) return;
    final held = Completer<FakeResponse>();
    gates.add(held);
    kit.adapter.on('GET', path, (_) => held.future);
  }

  /// Answers `GET [path]` with [response] in the loaded shot and holds it in
  /// the loading shot.
  void gate(String path, FakeResponse Function(RecordedRequest) response) {
    final held = Completer<FakeResponse>();
    gates.add(held);
    kit.adapter.on('GET', path, (request) {
      if (loading) return held.future;
      return response(request);
    });
  }
}

class _Screen {
  const _Screen({
    required this.name,
    required this.role,
    required this.serve,
    required this.page,
    this.height = _defaultHeight,
  });

  /// File name stem, `<name>-loading.png` and `<name>-loaded.png`.
  final String name;
  final String role;
  final void Function(_Env env) serve;
  final Widget Function(_Env env) page;

  /// Logical height of the view; taller shows more of the page.
  final double height;
}

Map<String, Object?> _photo(Map<String, Object?> json, int seed) =>
    json..['photo'] = FakePhotos.url(seed);

/// Members, a featured member, likes and stories for the loaded Home.
void _populate(HomeKit home) {
  home.active = [
    _photo(activeJson('k1', id: 9, name: 'Ananya Rao', age: 24), 9),
    _photo(activeJson('k2', id: 10, name: 'Mira', age: 26), 10),
    _photo(
      activeJson('k3', id: 11, name: 'Zoya Khan', age: 23, liked: true),
      11,
    ),
    _photo(activeJson('k4', id: 12, name: 'Diya', age: 25), 12),
  ];
  home.online = 12;
  home.featured = _photo(
    featuredJson(name: 'Riya Sharma', interests: ['Travel', 'Music', 'Food']),
    5,
  );
  home.roleOfFeatured = 'girl';
  home.likes = [
    _photo(likeJson(21, 'Meera', interestedInYou: true), 21),
    _photo(likeJson(22, 'Diya'), 22),
    _photo(likeJson(23, 'Kavya', likedBack: true), 23),
    _photo(likeJson(24, 'Ishita'), 24),
  ];
  home.likesTotal = 12;
  home.stories.replyStories(
    feed: [
      storyJson(11, 9, 'Ananya', caption: 'Golden hour'),
      storyJson(12, 10, 'Mira', viewed: true, following: true),
      storyJson(13, 11, 'Zoya'),
      storyJson(15, 12, 'Diya'),
      storyJson(16, 13, 'Naina'),
    ],
    mine: [storyJson(14, 1, 'Asha', mine: true)],
  );
}

/// Home for [env]: loaded with data, or with the profile (and everything
/// else) held, which is the page skeleton.
void _serveHome(_Env env) {
  _populate(env.home);
  for (final path in const [
    '/auth/me',
    '/home/active-profiles',
    '/home/likes-received',
    '/home/stories',
    '/spotlight/current',
    '/spotlight',
    '/chat/unread-count',
  ]) {
    env.hold(path);
  }
}

Widget _homePage(_Env env, String role) => MultiBlocProvider(
  providers: [
    BlocProvider<HomeBloc>(
      create: (_) => env.home.homeBloc()..add(const HomeStarted()),
    ),
    BlocProvider<StoriesRailBloc>(
      create: (_) => env.home.railBloc()..add(const StoriesRailStarted()),
    ),
    BlocProvider<ActiveCallBloc>.value(value: env.calls.bloc),
  ],
  child: HomePage(
    skeletonHint: HomeSkeletonHint(role: role, firstName: 'Asha'),
  ),
);

final _screens = <_Screen>[
  _Screen(
    name: 'home-boy',
    role: 'boy',
    height: 2500,
    serve: _serveHome,
    page: (env) => _homePage(env, 'boy'),
  ),
  _Screen(
    name: 'home-girl',
    role: 'girl',
    height: 2500,
    serve: _serveHome,
    page: (env) => _homePage(env, 'girl'),
  ),
  // Home's sections loading on their own, the profile already there.
  _Screen(
    name: 'home-boy-sections',
    role: 'boy',
    height: 2500,
    serve: (env) {
      _populate(env.home);
      for (final path in const [
        '/home/active-profiles',
        '/home/likes-received',
        '/home/stories',
        '/spotlight/current',
        '/spotlight',
        '/chat/unread-count',
      ]) {
        env.hold(path);
      }
    },
    page: (env) => _homePage(env, 'boy'),
  ),
  _Screen(
    name: 'home-girl-sections',
    role: 'girl',
    height: 2500,
    serve: (env) {
      _populate(env.home);
      for (final path in const [
        '/home/active-profiles',
        '/home/likes-received',
        '/home/stories',
        '/spotlight/current',
        '/spotlight',
        '/chat/unread-count',
      ]) {
        env.hold(path);
      }
    },
    page: (env) => _homePage(env, 'girl'),
  ),
  _Screen(
    name: 'stories-rail',
    role: 'girl',
    height: 330,
    serve: (env) {
      _populate(env.home);
      env.hold('/home/stories');
    },
    page: (env) => BlocProvider(
      create: (_) => env.home.railBloc()..add(const StoriesRailStarted()),
      child: const Padding(
        padding: EdgeInsets.all(20),
        child: StoriesRail(ownName: 'Asha'),
      ),
    ),
  ),
  _Screen(
    name: 'stories-rail-segmented',
    role: 'boy',
    height: 330,
    serve: (env) {
      _populate(env.home);
      env.hold('/home/stories');
    },
    page: (env) => BlocProvider(
      create: (_) => env.home.railBloc()..add(const StoriesRailStarted()),
      child: const Padding(
        padding: EdgeInsets.all(16),
        child: StoriesRail(ownName: 'Asha', look: StoriesRailLook.segmented),
      ),
    ),
  ),
  _Screen(
    name: 'explore-header',
    role: 'boy',
    height: 420,
    serve: (env) => env.gate(
      '/home/explore',
      (_) => FakeResponse.json(200, {
        'data': [
          for (var i = 0; i < 4; i++)
            memberJson(i + 1, 'Aadhya $i', role: 'girl', city: 'Mumbai')
              ..['photo'] = FakePhotos.url(i + 1)
              ..['age'] = 23 + i,
        ],
        'meta': {
          'current_page': 1,
          'last_page': 1,
          'total': 248,
          'per_page': 20,
        },
      }),
    ),
    page: (env) => BlocProvider(
      create: (_) => env.discovery.exploreBloc()..add(const ExploreStarted()),
      child: const ExplorePage(),
    ),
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

Future<void> _shoot(
  WidgetTester tester,
  _Screen screen, {
  required bool loading,
}) async {
  tester.view.physicalSize = Size(_width * _dpr, screen.height * _dpr);
  tester.view.devicePixelRatio = _dpr;
  addTearDown(tester.view.reset);

  final kit = ModuleTestKit();
  // The discovery kit first: the home kit's account answer must win.
  final discovery = DiscoveryKit(kit, role: screen.role);
  final home = HomeKit(kit, role: screen.role);
  final calls = CallHarness(role: screen.role);
  final env = _Env(kit, discovery, home, calls, loading: loading);
  screen.serve(env);
  addTearDown(() async {
    for (final gate in env.gates) {
      if (!gate.isCompleted) {
        gate.complete(FakeResponse.json(500, {'message': 'Boom.'}));
      }
    }
    AppToast.dismiss();
    await tester.pumpWidget(const SizedBox());
    await calls.close(tester);
    await home.dispose();
    await discovery.dispose();
    await kit.dispose();
  });

  await pumpRouted(
    tester,
    mediaAuth: home.mediaAuth,
    initial: '/shot',
    routes: [
      GoRoute(
        path: '/shot',
        builder: (context, state) => Scaffold(body: screen.page(env)),
      ),
    ],
  );
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  });
  await tester.pumpAndSettle();
  if (!loading) await FakePhotos.settle(tester);
  final name = '${screen.name}-${loading ? 'loading' : 'loaded'}';
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('$name.png'));
  final error = tester.takeException();
  if (error != null) _exceptions.add('$name: $error');

  // Release the held requests so no request timeout outlives the test.
  for (final gate in env.gates) {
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
      'home skeleton screenshots',
      () {},
      skip: 'set --dart-define=LUVZY_SHOTS_DIR=<dir> to capture',
    );
    return;
  }

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    FakePhotos.install();
    await loadAppFonts();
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

  for (final screen in _screens) {
    for (final loading in const [true, false]) {
      testWidgets('${screen.name} ${loading ? 'loading' : 'loaded'}', (
        tester,
      ) async {
        // Real (blurred) shadows so glows look as on a device.
        debugDisableShadows = false;
        try {
          await _shoot(tester, screen, loading: loading);
        } finally {
          debugDisableShadows = true;
        }
      });
    }
  }
}
