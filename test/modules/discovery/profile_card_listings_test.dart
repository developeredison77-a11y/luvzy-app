import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/discovery/domain/entities/explore.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_event.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/pages/explore_page.dart';
import 'package:luvzy_app/modules/discovery/likes/presentation/bloc/likes_event.dart';
import 'package:luvzy_app/modules/discovery/likes/presentation/pages/likes_page.dart';
import 'package:luvzy_app/modules/discovery/matches/presentation/pages/matches_page.dart';
import 'package:luvzy_app/modules/discovery/online/presentation/pages/online_page.dart';
import 'package:luvzy_app/shared/widgets/profile_card/profile_card.dart';

import '../../fakes/discovery/discovery_kit.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/pump_app.dart';

const _longName = 'Maximiliana Chakraborty-Venkataraghavan';

List<Map<String, Object?>> _members(String role) => [
  for (var i = 1; i <= 5; i++)
    {
      ...memberJson(
        i,
        i.isEven ? _longName : 'Mira$i',
        city: 'Thiruvananthapuram Municipal Corporation',
        online: i != 3,
        role: role,
        actions: i == 4 ? const ['chat'] : const ['video', 'audio', 'chat'],
      ),
      'work': 'Senior distinguished principal design engineer $i',
    },
];

typedef _Pump = Future<void> Function(WidgetTester tester, DiscoveryKit kit);

final _listings = <String, _Pump>{
  'explore': (tester, kit) async {
    kit.kit.adapter.reply(
      'GET',
      '/home/explore',
      200,
      pageJson(_members('girl')),
    );
    await pumpApp(
      tester,
      BlocProvider(
        create: (_) => kit.exploreBloc()..add(const ExploreStarted()),
        child: const ExplorePage(),
      ),
      mediaAuth: kit.mediaAuth,
    );
  },
  'online': (tester, kit) async {
    kit.kit.adapter.reply(
      'GET',
      '/home/explore',
      200,
      pageJson(_members('girl')),
    );
    await pumpApp(
      tester,
      BlocProvider(
        create: (_) =>
            kit.exploreBloc(ExploreScope.onlineNow)
              ..add(const ExploreStarted()),
        child: const OnlinePage(),
      ),
      mediaAuth: kit.mediaAuth,
    );
  },
  'likes': (tester, kit) async {
    kit.kit.adapter.reply(
      'GET',
      '/home/likes-received',
      200,
      pageJson([
        for (final m in _members('boy'))
          {
            ...m,
            'liked_you': true,
            'interested_in_you': false,
            'liked_back': m['id'] == 1,
            'received_at': '2026-11-19T06:30:00+00:00',
          },
      ]),
    );
    await pumpApp(
      tester,
      BlocProvider(
        create: (_) => kit.likesBloc()..add(const LikesStarted()),
        child: const LikesPage(),
      ),
      mediaAuth: kit.mediaAuth,
    );
  },
  'matches': (tester, kit) async {
    kit.kit.adapter.reply(
      'GET',
      '/home/explore',
      200,
      pageJson(_members('boy')),
    );
    await pumpApp(
      tester,
      MatchesPage(createBloc: kit.exploreBloc),
      mediaAuth: kit.mediaAuth,
    );
  },
};

void main() {
  for (final entry in _listings.entries) {
    for (final width in const [320.0, 390.0, 430.0]) {
      for (final scale in const [1.0, 2.0]) {
        testWidgets('${entry.key} at ${width.toInt()} wide, text x$scale', (
          tester,
        ) async {
          tester.view.physicalSize = Size(width * 2, 2400);
          tester.view.devicePixelRatio = 2;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final kit = DiscoveryKit(ModuleTestKit(), role: 'boy');
          addTearDown(() async {
            await tester.pumpWidget(const SizedBox());
            await kit.dispose();
            await kit.kit.dispose();
          });
          await entry.value(tester, kit);
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(ProfileCard), findsWidgets);
        });
      }
    }
  }
}
