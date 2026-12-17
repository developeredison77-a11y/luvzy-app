// Widget tests of the home stories section visibility: the section is
// hidden while the admin has stories switched off, and shown when they
// are on.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_bloc.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_event.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/widgets/stories_section_visibility.dart';

import '../../fakes/stories/stories_kit.dart';
import '../../fakes/support/module_test_kit.dart';

void main() {
  late ModuleTestKit kit;
  late StoriesKit stories;

  setUp(() {
    StoriesSectionVisibility.resetMemory();
    kit = ModuleTestKit();
    stories = StoriesKit(kit);
  });
  tearDown(() async {
    await stories.dispose();
    await kit.dispose();
  });

  Future<void> pumpVisibility(
    WidgetTester tester, {
    required bool enabled,
  }) async {
    if (enabled) {
      stories.replyStories();
    } else {
      stories.replyStories(settings: {'enabled': false});
      kit.adapter.reply('GET', '/home/stories', 404, {'message': 'x'});
    }
    final bloc = stories.railBloc();
    addTearDown(bloc.close);
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider<StoriesRailBloc>.value(
          value: bloc,
          child: const Scaffold(
            body: StoriesSectionVisibility(child: Text('stories section')),
          ),
        ),
      ),
    );
    bloc.add(const StoriesRailStarted());
    await tester.pumpAndSettle();
  }

  testWidgets('hides the section when stories are switched off', (
    tester,
  ) async {
    await pumpVisibility(tester, enabled: false);
    expect(find.text('stories section'), findsNothing);
  });

  testWidgets('shows the section again when the admin switches stories on', (
    tester,
  ) async {
    await pumpVisibility(tester, enabled: false);
    expect(find.text('stories section'), findsNothing);

    stories.replyStories();
    kit.pushUpdate(['stories', 'home']);
    await letRealtimeArriveUntil(
      tester,
      () => find.text('stories section').evaluate().isNotEmpty,
    );
    expect(find.text('stories section'), findsOneWidget);

    stories.replyStories(settings: {'enabled': false});
    kit.pushUpdate(['stories', 'home']);
    await letRealtimeArriveUntil(
      tester,
      () => find.text('stories section').evaluate().isEmpty,
    );
    expect(find.text('stories section'), findsNothing);
  });

  testWidgets('shows the section when stories are switched on', (tester) async {
    await pumpVisibility(tester, enabled: true);
    expect(find.text('stories section'), findsOneWidget);
  });
}
