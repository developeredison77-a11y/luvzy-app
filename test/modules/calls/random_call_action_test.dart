import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_state.dart';
import 'package:luvzy_app/modules/calls/random/presentation/random_call_action.dart';

import '../../fakes/calls/call_harness.dart';
import '../../helpers/pump_app.dart';

Future<(CallHarness, List<RandomCallView>)> _pump(
  WidgetTester tester, {
  String? role = 'boy',
}) async {
  final h = CallHarness();
  addTearDown(h.dispose);
  final views = <RandomCallView>[];
  await pumpApp(
    tester,
    RandomCallAction(
      readRole: () => role,
      builder: (context, view) {
        views.add(view);
        return TextButton(onPressed: view.start, child: const Text('go'));
      },
    ),
    providers: [BlocProvider<ActiveCallBloc>.value(value: h.bloc)],
  );
  await tester.pump();
  return (h, views);
}

void main() {
  testWidgets('a boy may start; a girl or unknown role may not', (
    tester,
  ) async {
    var (_, views) = await _pump(tester);
    expect(views.last.eligible, isTrue);
    expect(views.last.busy, isFalse);
    expect(views.last.start, isNotNull);

    (_, views) = await _pump(tester, role: 'girl');
    expect(views.last.eligible, isFalse);
    expect(views.last.start, isNull);

    (_, views) = await _pump(tester, role: null);
    expect(views.last.eligible, isFalse);
    expect(views.last.start, isNull);
  });

  testWidgets('a double tap sends one request', (tester) async {
    final (h, _) = await _pump(tester);
    final before = h.api.sent('GET', '/calls/config').length;
    await tester.tap(find.text('go'));
    await tester.tap(find.text('go'));
    await tester.pump();
    // Let the call flow's request finish so no timer outlives the test.
    await tester.pump(const Duration(seconds: 25));
    expect(h.api.sent('GET', '/calls/config'), hasLength(before + 1));
  });

  testWidgets('is busy while the call is being prepared', (tester) async {
    final (h, views) = await _pump(tester);
    await tester.tap(find.text('go'));
    await tester.pump();
    expect(h.bloc.state, isA<ActiveCallPreparing>());
    expect(views.last.busy, isTrue);
    expect(views.last.start, isNull);
    expect(views.last.eligible, isTrue);
    await tester.pump(const Duration(seconds: 25));
  });
}
