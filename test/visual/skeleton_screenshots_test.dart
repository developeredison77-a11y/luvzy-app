// Screenshot harness for loading skeletons: a skeleton must be the page's real
// layout, so for every converted screen this writes the page in its loading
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
// To add a screen, append a `_Screen` to [_screens]: give it a name, a
// `serve` that registers the fake API (use `gate` so the loading shot holds
// the request) and a `page` that builds the screen with its Bloc.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/modules/discovery/domain/entities/explore.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_event.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/pages/explore_page.dart';
import 'package:luvzy_app/modules/discovery/likes/presentation/bloc/likes_event.dart';
import 'package:luvzy_app/modules/discovery/likes/presentation/pages/likes_page.dart';
import 'package:luvzy_app/modules/discovery/matches/presentation/pages/matches_page.dart';
import 'package:luvzy_app/modules/discovery/member_profile/presentation/bloc/member_profile_event.dart';
import 'package:luvzy_app/modules/discovery/member_profile/presentation/pages/member_profile_page.dart';
import 'package:luvzy_app/modules/discovery/online/presentation/pages/online_page.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../fakes/core/fake_http_adapter.dart';
import '../fakes/discovery/discovery_kit.dart';
import '../fakes/support/module_test_kit.dart';
import '../helpers/app_fonts.dart';
import '../helpers/fake_photos.dart';

const _shotsDir = String.fromEnvironment('LUVZY_SHOTS_DIR');
const _width = 360.0;
const _defaultHeight = 800.0;
const _dpr = 2.0;

/// What a screen needs to be shot: the fake API of one state and the page.
class _Env {
  _Env(this.kit, this.discovery, {required this.loading});

  final ModuleTestKit kit;
  final DiscoveryKit discovery;

  /// True for the loading shot: [gate]d requests are held.
  final bool loading;
  final gates = <Completer<FakeResponse>>[];

  /// Answers `GET [path]` with [response] in the loaded shot and holds it
  /// (until the test ends) in the loading shot.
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
    required this.serve,
    required this.page,
    this.height = _defaultHeight,
  });

  /// File name stem, `<name>-loading.png` and `<name>-loaded.png`.
  final String name;
  final void Function(_Env env) serve;
  final Widget Function(_Env env) page;

  /// Logical height of the view; taller shows more list rows.
  final double height;
}

/// A fake member with a generated portrait, as the API sends it.
Map<String, Object?> _member(
  int id,
  String name, {
  String role = 'girl',
  bool online = false,
  bool? liked,
  List<String> actions = const ['video', 'audio', 'chat'],
  String city = 'Mumbai',
}) =>
    memberJson(
        id,
        name,
        city: city,
        role: role,
        online: online,
        liked: liked,
        actions: actions,
      )
      ..['photo'] = FakePhotos.url(id)
      ..['age'] = 22 + id % 9;

const _girls = [
  'Aadhya Nair',
  'Meera',
  'Kavya Iyer',
  'Diya',
  'Ishita Rao',
  'Naina',
];

List<Map<String, Object?>> _members({bool? liked}) => [
  for (var i = 0; i < _girls.length; i++)
    _member(i + 1, _girls[i], online: i.isEven, liked: liked),
];

final _screens = <_Screen>[
  _Screen(
    name: 'member-profile',
    serve: (env) {
      env.gate(
        '/home/profiles/1',
        (_) => FakeResponse.json(200, {
          'data': {
            ..._member(1, 'Aadhya Nair', online: true),
            'bio':
                'Coffee, long walks and old Hindi songs. I love travelling to '
                'small towns, trying street food and good conversations that '
                'last past midnight.',
            'work': 'Product designer',
            'city': 'Bengaluru',
            'interests': ['Travel', 'Music', 'Photography', 'Cooking', 'Yoga'],
          },
          'liked': false,
          'interest_sent': false,
        }),
      );
    },
    page: (env) => BlocProvider(
      create: (_) =>
          env.discovery.memberBloc(1)..add(const MemberProfileStarted()),
      child: const MemberProfilePage(),
    ),
  ),
  _Screen(
    name: 'explore',
    height: 1200,
    serve: (env) => env.gate(
      '/home/explore',
      (_) => FakeResponse.json(200, pageJson(_members().take(4).toList())),
    ),
    page: (env) => BlocProvider(
      create: (_) => env.discovery.exploreBloc()..add(const ExploreStarted()),
      child: const ExplorePage(),
    ),
  ),
  _Screen(
    name: 'online',
    height: 1500,
    serve: (env) => env.gate(
      '/home/explore',
      (_) => FakeResponse.json(200, pageJson(_members())),
    ),
    page: (env) => BlocProvider(
      create: (_) =>
          env.discovery.exploreBloc(ExploreScope.onlineNow)
            ..add(const ExploreStarted()),
      child: const OnlinePage(),
    ),
  ),
  _Screen(
    name: 'likes',
    height: 1500,
    serve: (env) => env.gate(
      '/home/likes-received',
      (_) => FakeResponse.json(
        200,
        pageJson([
          for (var i = 0; i < _girls.length; i++)
            {
              ..._member(i + 1, _girls[i], online: i.isEven),
              'liked_you': true,
              'interested_in_you': false,
              'liked_back': i % 3 == 2,
              'received_at': '2026-12-0${i + 1}T06:30:00+00:00',
            },
        ]),
      ),
    ),
    page: (env) => BlocProvider(
      create: (_) => env.discovery.likesBloc()..add(const LikesStarted()),
      child: const LikesPage(),
    ),
  ),
  _Screen(
    name: 'matches',
    height: 1500,
    serve: (env) => env.gate(
      '/home/explore',
      (_) => FakeResponse.json(200, pageJson(_members(liked: true))),
    ),
    page: (env) => MatchesPage(createBloc: env.discovery.exploreBloc),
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
  final discovery = DiscoveryKit(kit);
  final env = _Env(kit, discovery, loading: loading);
  screen.serve(env);
  addTearDown(() async {
    for (final gate in env.gates) {
      if (!gate.isCompleted) {
        gate.complete(FakeResponse.json(500, {'message': 'Boom.'}));
      }
    }
    AppToast.dismiss();
    await tester.pumpWidget(const SizedBox());
    await discovery.dispose();
    await kit.dispose();
  });

  await pumpRouted(
    tester,
    mediaAuth: discovery.mediaAuth,
    initial: '/shot',
    routes: [
      GoRoute(
        path: '/shot',
        builder: (context, state) => Scaffold(body: screen.page(env)),
      ),
    ],
  );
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
      'skeleton screenshots',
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
