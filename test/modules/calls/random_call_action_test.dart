import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_target.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_event.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_state.dart';
import 'package:luvzy_app/modules/calls/random/presentation/random_call_action.dart';
import 'package:luvzy_app/shared/style/app_theme.dart';

import '../../fakes/calls/call_harness.dart';

class _Rig {
  _Rig(this.h, String? role) {
    router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: RandomCallAction(
              readRole: () => role,
              builder: (context, view) {
                views.add(view);
                return TextButton(
                  onPressed: view.start,
                  child: const Text('go'),
                );
              },
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.randomCall,
          builder: (context, state) {
            queries.add(state.uri.queryParameters['type']);
            return const Scaffold(body: Text('random page'));
          },
        ),
      ],
    );
  }

  final CallHarness h;
  late final GoRouter router;
  final views = <RandomCallView>[];

  /// The `type` of the random route each time it was built.
  final queries = <String?>[];
}

Future<_Rig> _pump(WidgetTester tester, {String? role = 'boy'}) async {
  final h = CallHarness();
  addTearDown(h.dispose);
  final rig = _Rig(h, role);
  addTearDown(rig.router.dispose);
  await tester.pumpWidget(
    BlocProvider<ActiveCallBloc>.value(
      value: h.bloc,
      child: MaterialApp.router(
        theme: AppTheme.dark,
        locale: const Locale('en'),
        supportedLocales: const [Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: rig.router,
      ),
    ),
  );
  await tester.pump();
  return rig;
}

void main() {
  testWidgets('a boy may start; a girl or unknown role may not', (
    tester,
  ) async {
    var rig = await _pump(tester);
    expect(rig.views.last.eligible, isTrue);
    expect(rig.views.last.busy, isFalse);
    expect(rig.views.last.start, isNotNull);

    rig = await _pump(tester, role: 'girl');
    expect(rig.views.last.eligible, isFalse);
    expect(rig.views.last.start, isNull);

    rig = await _pump(tester, role: null);
    expect(rig.views.last.eligible, isFalse);
    expect(rig.views.last.start, isNull);
  });

  testWidgets('a tap opens the Random Call page, a double tap only once', (
    tester,
  ) async {
    final rig = await _pump(tester);
    await tester.tap(find.text('go'));
    await tester.tap(find.text('go'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('random page'), findsOneWidget);
    expect(rig.queries.toSet(), {'video'});
    // One page on the stack: a single back returns to the control.
    rig.router.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('go'), findsOneWidget);
    // The page, not the action, places the call.
    expect(rig.h.api.sent('POST', '/calls'), isEmpty);
    expect(rig.h.api.sent('GET', '/calls/config'), isEmpty);
    expect(rig.h.bloc.state, isA<ActiveCallIdle>());
  });

  testWidgets('a girl cannot open the page', (tester) async {
    final rig = await _pump(tester, role: 'girl');
    await tester.tap(find.text('go'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('random page'), findsNothing);
    expect(rig.queries, isEmpty);
  });

  testWidgets('is busy while a call is being prepared', (tester) async {
    final rig = await _pump(tester);
    rig.h.bloc.add(const OutgoingCallRequested(StartCallRequest.random()));
    await tester.pump();
    expect(rig.h.bloc.state, isA<ActiveCallPreparing>());
    await tester.pump();
    expect(rig.views.last.busy, isTrue);
    expect(rig.views.last.start, isNull);
    expect(rig.views.last.eligible, isTrue);
    await tester.pump(const Duration(seconds: 25));
  });
}
