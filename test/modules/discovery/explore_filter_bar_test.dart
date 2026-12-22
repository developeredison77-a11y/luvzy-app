// Explore's filter section: search box, City/Interest pickers, Online now,
// Clear All, active chips, "More filters" sheet, count and sort.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_event.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/pages/explore_page.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/discovery/discovery_kit.dart';
import '../../fakes/support/module_test_kit.dart';

final _en = appText;

class _Page {
  _Page(this.kit);

  final ModuleTestKit kit;

  FakeHttpAdapter get adapter => kit.adapter;

  List<RecordedRequest> get asked =>
      adapter.sent('GET', '/home/explore').toList();

  Map<String, String> get last => asked.last.uri.queryParameters;
}

Future<_Page> _pump(
  WidgetTester tester, {
  String role = 'boy',
  int total = 128,
  Size? size,
  double textScale = 1,
  bool inShell = false,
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
  kit.adapter.reply(
    'GET',
    '/home/explore',
    200,
    pageJson([memberJson(1, 'Mira')], total: total),
  );
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await discovery.dispose();
    await kit.dispose();
  });
  final explore = GoRoute(
    path: AppRoutes.explore,
    builder: (context, state) => Scaffold(
      body: MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: BlocProvider(
          create: (_) => discovery.exploreBloc()..add(const ExploreStarted()),
          child: const ExplorePage(),
        ),
      ),
    ),
  );
  if (inShell) {
    // Like the app: Explore inside a shell whose own overlay (the sticky
    // Start Random Call button) sits above the shell's navigator.
    await pumpRouted(
      tester,
      mediaAuth: discovery.mediaAuth,
      initial: AppRoutes.explore,
      routes: [
        ShellRoute(
          builder: (context, state, child) => Stack(
            children: [
              child,
              const Align(
                alignment: Alignment.bottomCenter,
                child: Text('sticky-button'),
              ),
            ],
          ),
          routes: [explore],
        ),
      ],
    );
    return _Page(kit);
  }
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
    ],
  );
  return _Page(kit);
}

Future<void> _pickCity(WidgetTester tester, String city) async {
  await tester.tap(find.text(_en.discoveryExploreCity));
  await tester.pumpAndSettle();
  await tester.tap(find.text(city).last);
  await tester.pumpAndSettle();
}

void main() {
  for (final role in const ['boy', 'girl']) {
    testWidgets('renders the filter section ($role viewer)', (tester) async {
      await _pump(tester, role: role);
      // A girl browsing boys gets no age or "Available for" filters.
      expect(
        find.byIcon(Icons.tune),
        role == 'girl' ? findsNothing : findsOneWidget,
      );
      expect(find.text(_en.discoveryExploreCity), findsOneWidget);
      expect(find.text(_en.discoveryExploreInterest), findsOneWidget);
      expect(find.text(_en.discoveryExploreOnlineNow), findsOneWidget);
      expect(find.text(_en.discoveryExploreSortRecommended), findsOneWidget);
      expect(find.text('128 people found', findRichText: true), findsOneWidget);
      // Nothing is active yet.
      expect(find.text(_en.discoveryExploreClearAll), findsNothing);
    });
  }

  testWidgets('Online now flips at once, both ways, with no confirm popup', (
    tester,
  ) async {
    final page = await _pump(tester);
    await tester.tap(find.text(_en.discoveryExploreOnlineNow));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(page.last['online_only'], '1');
    await tester.tap(find.text(_en.discoveryExploreOnlineNow));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(page.last.containsKey('online_only'), isFalse);
  });

  testWidgets('count uses the singular for one person', (tester) async {
    await _pump(tester, total: 1);
    expect(find.text('1 person found', findRichText: true), findsOneWidget);
  });

  testWidgets('a picked city shows as a chip and the x removes it', (
    tester,
  ) async {
    final page = await _pump(tester);
    await _pickCity(tester, 'Kochi');
    expect(page.last['city'], 'Kochi');
    expect(
      find.bySemanticsLabel(_en.discoveryExploreRemoveFilter('Kochi')),
      findsOneWidget,
    );
    final before = page.asked.length;

    await tester.tap(
      find.bySemanticsLabel(_en.discoveryExploreRemoveFilter('Kochi')),
    );
    await tester.pumpAndSettle();
    expect(page.asked.length, before + 1);
    expect(page.last.containsKey('city'), isFalse);
    expect(
      find.bySemanticsLabel(_en.discoveryExploreRemoveFilter('Kochi')),
      findsNothing,
    );
  });

  testWidgets(
    'Clear All resets everything but keeps the sort, in one request',
    (tester) async {
      final page = await _pump(tester);
      await tester.enterText(find.byType(TextField), 'mir');
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pumpAndSettle();
      await _pickCity(tester, 'Kochi');
      await tester.tap(find.text(_en.discoveryExploreOnlineNow));
      await tester.pumpAndSettle();
      await tester.tap(find.text(_en.discoveryExploreSortRecommended));
      await tester.pumpAndSettle();
      await tester.tap(find.text(_en.discoveryExploreSortRecent).last);
      await tester.pumpAndSettle();
      expect(page.last['sort'], 'recent');
      expect(page.last['online_only'], '1');
      final before = page.asked.length;

      await tester.tap(find.text(_en.discoveryExploreClearAll));
      await tester.pumpAndSettle();

      expect(page.asked.length, before + 1);
      expect(page.last.keys.toSet(), {'page', 'per_page', 'sort'});
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        '',
      );
      expect(find.text(_en.discoveryExploreClearAll), findsNothing);
    },
  );

  testWidgets('the filter sheets open above the shell, so its sticky button '
      'cannot cover them', (tester) async {
    await _pump(tester, inShell: true);
    final root = tester.state<NavigatorState>(find.byType(Navigator).first);

    // More filters: its Show results button is reachable.
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    final sheet = find.text(_en.discoveryExploreMoreFilters);
    expect(sheet, findsOneWidget);
    expect(
      tester.state<NavigatorState>(
        find.ancestor(of: sheet, matching: find.byType(Navigator)).first,
      ),
      root,
    );
    await tester.tap(find.text(_en.discoveryExploreShowResults));
    await tester.pumpAndSettle();
    expect(sheet, findsNothing);

    // The City picker too.
    await tester.tap(find.text(_en.discoveryExploreCity));
    await tester.pumpAndSettle();
    final option = find.text('Kochi').last;
    expect(
      tester.state<NavigatorState>(
        find.ancestor(of: option, matching: find.byType(Navigator)).first,
      ),
      root,
    );
  });

  testWidgets('More filters applies age and actions only on Show results', (
    tester,
  ) async {
    final page = await _pump(tester);
    final before = page.asked.length;

    // Dismissing changes nothing.
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    await tester.tap(find.text('18-24'));
    await tester.tap(find.text(_en.discoveryExploreActionVideo));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(page.asked.length, before);
    expect(find.text(_en.discoveryExploreMoreFilters), findsNothing);

    // Show results applies them.
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    await tester.tap(find.text('25-29'));
    await tester.tap(find.text(_en.discoveryExploreActionVideo));
    await tester.tap(find.text(_en.discoveryExploreActionChat));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_en.discoveryExploreShowResults));
    await tester.pumpAndSettle();
    expect(page.asked.length, before + 1);
    expect(page.asked.last.uri.queryParametersAll['actions[]'], [
      'video',
      'chat',
    ]);
    expect(page.last['age_range'], '25-29');
    expect(find.text(_en.discoveryExploreAgeChip('25-29')), findsOneWidget);
    expect(find.text(_en.discoveryExploreActionVideo), findsOneWidget);

    // Removing an action chip drops only that action.
    await tester.tap(
      find.bySemanticsLabel(
        _en.discoveryExploreRemoveFilter(_en.discoveryExploreActionVideo),
      ),
    );
    await tester.pumpAndSettle();
    expect(page.asked.last.uri.queryParametersAll['actions[]'], ['chat']);

    // Reset clears the sheet's choices; applying sends none.
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_en.discoveryExploreReset));
    await tester.tap(find.text(_en.discoveryExploreShowResults));
    await tester.pumpAndSettle();
    expect(page.last.containsKey('age_range'), isFalse);
    expect(
      page.asked.last.uri.queryParametersAll.containsKey('actions[]'),
      isFalse,
    );
  });

  testWidgets('choosing Most Recent sends sort=recent, Recommended omits it', (
    tester,
  ) async {
    final page = await _pump(tester);
    expect(page.last.containsKey('sort'), isFalse);
    await tester.tap(find.text(_en.discoveryExploreSortRecommended));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_en.discoveryExploreSortRecent).last);
    await tester.pumpAndSettle();
    expect(page.last['sort'], 'recent');
    // The sort is not a chip and does not light Clear All.
    expect(find.text(_en.discoveryExploreClearAll), findsNothing);

    await tester.tap(find.text(_en.discoveryExploreSortRecent));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_en.discoveryExploreSortRecommended).last);
    await tester.pumpAndSettle();
    expect(page.last.containsKey('sort'), isFalse);
  });

  for (final scale in const [1.0, 2.0]) {
    testWidgets('no overflow at 320 dp, text scale $scale, all filters on', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        size: const Size(320, 1400),
        textScale: scale,
      );
      await _pickCity(tester, 'Kochi');
      await tester.tap(find.text(_en.discoveryExploreOnlineNow));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.tune));
      await tester.pumpAndSettle();
      await tester.tap(find.text('18-24'));
      await tester.tap(find.text(_en.discoveryExploreActionVideo));
      await tester.tap(find.text(_en.discoveryExploreActionAudio));
      await tester.tap(find.text(_en.discoveryExploreActionChat));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text(_en.discoveryExploreShowResults));
      await tester.pumpAndSettle();
      expect(page.last['age_range'], '18-24');
      expect(tester.takeException(), isNull);
    });
  }
}
