// The summary after an answered call and the caller's rating: bloc rules
// (server-final call, stars, comment, skip, 422, 409/403) and the screen
// (answered vs never connected, caller vs host).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/calls/call_dock/presentation/bloc/call_dock_bloc.dart';
import 'package:luvzy_app/modules/calls/call_summary/presentation/bloc/call_summary_bloc.dart';
import 'package:luvzy_app/modules/calls/call_summary/presentation/bloc/call_summary_event.dart';
import 'package:luvzy_app/modules/calls/call_summary/presentation/bloc/call_summary_state.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_outcomes.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_event.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_state.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/call_pip_bloc.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/pages/live_call_page.dart';
import 'package:luvzy_app/shared/style/app_theme.dart';
import 'package:luvzy_app/shared/widgets/rating_stars.dart';

import '../../fakes/calls/call_harness.dart';
import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/calls/call_widgets.dart';
import '../../helpers/field_error_finders.dart';
import '../../helpers/pump_app.dart';

final _en = appText;

/// A finished, answered call as the server reports it.
Map<String, Object?> _ended({
  String direction = 'outgoing',
  Map<String, Object?>? rating,
  Map<String, Object?>? earnings,
}) => callJson(
  status: 'ended',
  direction: direction,
  duration: 140,
  answered: true,
  billedMinutes: 3,
  coinsCharged: 120,
  rating: rating,
  earnings: earnings,
);

void _stubFinal(CallHarness h, Map<String, Object?> call) =>
    h.api.reply('GET', '/calls/5', 200, callBody(call));

Future<CallSummaryState> _next(
  CallSummaryBloc bloc,
  bool Function(CallSummaryState) test,
) => bloc.stream.firstWhere(test);

void main() {
  group('CallSummaryBloc', () {
    late CallHarness h;
    late CallSummaryBloc bloc;

    setUp(() {
      h = CallHarness();
      bloc = callSummaryBlocFor(h.repository);
    });
    tearDown(() async {
      await bloc.close();
      await h.dispose();
    });

    CallSummaryOpened open() => CallSummaryOpened(
      callRecord(callJson(status: 'ongoing', direction: 'outgoing')),
      null,
    );

    test('shows the snapshot, then the final call from the server', () async {
      _stubFinal(h, _ended(rating: {'can_rate': true}));
      final states = <CallSummaryState>[];
      final sub = bloc.stream.listen(states.add);
      bloc.add(open());
      await _next(bloc, (s) => s is CallSummaryReady);
      await sub.cancel();
      expect(states.first, isA<CallSummaryRefreshing>());
      final ready = states.last as CallSummaryReady;
      expect(ready.call.durationSeconds, 140);
      expect(ready.call.coinsCharged, 120);
      expect(ready.canRate, isTrue);
      expect(h.api.sent('GET', '/calls/5'), hasLength(1));
    });

    test('a failed fetch keeps the snapshot and offers no rating', () async {
      h.api.reply('GET', '/calls/5', 500, {'message': 'boom'});
      bloc.add(open());
      final ready =
          await _next(bloc, (s) => s is CallSummaryReady) as CallSummaryReady;
      expect(ready.call.status.name, 'ongoing');
      expect(ready.canRate, isFalse);
    });

    test('the host never gets a rating prompt: stars are ignored', () async {
      _stubFinal(h, _ended(direction: 'incoming'));
      bloc.add(open());
      await _next(bloc, (s) => s is CallSummaryReady);
      bloc
        ..add(const CallSummaryStarsChosen(4))
        ..add(const CallSummaryRatingSubmitted('hi'));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect((bloc.state as CallSummaryReady).stars, 0);
      expect(h.api.sent('POST', '/calls/5/rating'), isEmpty);
    });

    Future<void> openRatable() async {
      _stubFinal(h, _ended(rating: {'can_rate': true}));
      bloc.add(open());
      await _next(bloc, (s) => s is CallSummaryReady);
    }

    test('submits stars and the trimmed comment, then finishes', () async {
      h.api.reply('POST', '/calls/5/rating', 201, {
        'data': {
          'call': _ended(),
          'rating': {'can_rate': false, 'stars': 4, 'skipped': false},
        },
      });
      await openRatable();
      bloc
        ..add(const CallSummaryStarsChosen(4))
        ..add(const CallSummaryRatingSubmitted('  Lovely talk  '));
      final done =
          await _next(bloc, (s) => s is CallSummaryFinished)
              as CallSummaryFinished;
      expect(done.outcome, CallSummaryOutcome.rated);
      expect(h.api.sent('POST', '/calls/5/rating').single.json, {
        'stars': 4,
        'comment': 'Lovely talk',
      });
    });

    test('an empty comment is left out; no stars sends nothing', () async {
      h.api.reply('POST', '/calls/5/rating', 201, {
        'data': {'call': _ended()},
      });
      await openRatable();
      bloc.add(const CallSummaryRatingSubmitted(''));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(h.api.sent('POST', '/calls/5/rating'), isEmpty);
      bloc
        ..add(const CallSummaryStarsChosen(5))
        ..add(const CallSummaryRatingSubmitted(''));
      await _next(bloc, (s) => s is CallSummaryFinished);
      expect(h.api.sent('POST', '/calls/5/rating').single.json, {'stars': 5});
    });

    test(
      'a refused comment (422) keeps the stars and the server error',
      () async {
        h.api.reply('POST', '/calls/5/rating', 422, {
          'message': 'Invalid',
          'errors': {
            'comment': ['Please do not share contact details.'],
          },
        });
        await openRatable();
        bloc
          ..add(const CallSummaryStarsChosen(3))
          ..add(const CallSummaryRatingSubmitted('call me 9999999999'));
        final ready =
            await _next(bloc, (s) => s is CallSummaryReady && s.failure != null)
                as CallSummaryReady;
        expect(ready.stars, 3);
        expect(ready.failure!.kind, FailureKind.validation);
        expect(
          ready.failure!.fieldError('comment'),
          'Please do not share contact details.',
        );
        expect(ready.canRate, isTrue);
      },
    );

    test('a 403 terms_acceptance_required keeps the stars for a retry once '
        'the terms are accepted', () async {
      h.api.reply('POST', '/calls/5/rating', 403, {
        'message': 'Please accept the current Terms.',
        'code': 'terms_acceptance_required',
      });
      await openRatable();
      bloc
        ..add(const CallSummaryStarsChosen(4))
        ..add(const CallSummaryRatingSubmitted(''));
      final ready =
          await _next(bloc, (s) => s is CallSummaryReady && s.failure != null)
              as CallSummaryReady;
      expect(ready.stars, 4);
      expect(ready.failure!.code, 'terms_acceptance_required');
      expect(ready.canRate, isTrue);
    });

    for (final (status, message) in [
      (409, 'You already rated or skipped this call.'),
      (409, 'The time to rate this call has passed.'),
      (403, 'Rating is not available for this call.'),
    ]) {
      test('$status "$message" closes quietly', () async {
        h.api
          ..reply('POST', '/calls/5/rating', status, {'message': message})
          ..reply('POST', '/calls/5/rating/skip', status, {'message': message});
        await openRatable();
        bloc
          ..add(const CallSummaryStarsChosen(5))
          ..add(const CallSummaryRatingSubmitted(''));
        final done =
            await _next(bloc, (s) => s is CallSummaryFinished)
                as CallSummaryFinished;
        expect(done.outcome, CallSummaryOutcome.alreadyDone);
      });
    }

    test('a summary dismissed meanwhile is not brought back by a late '
        'answer', () async {
      _stubFinal(h, _ended(rating: {'can_rate': true}));
      h.api.hold('/calls/5');
      bloc.add(open());
      await _next(bloc, (s) => s is CallSummaryRefreshing);
      bloc.add(const CallSummaryDismissed());
      await _next(bloc, (s) => s is CallSummaryHidden);
      h.api.release('/calls/5');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state, isA<CallSummaryHidden>());
    });

    test('a call the client ended locally shows its local numbers, then the '
        'server final once it is settled', () async {
      final polling = callSummaryBlocFor(
        h.repository,
        pollDelays: const [
          Duration(milliseconds: 1),
          Duration(milliseconds: 1),
        ],
      );
      addTearDown(polling.close);
      var answers = 0;
      h.api.on('GET', '/calls/5', (_) {
        answers++;
        return FakeResponse.json(
          200,
          callBody(
            answers < 3
                ? callJson(status: 'ongoing', answered: true, duration: 76)
                : _ended(),
          ),
        );
      });
      final states = <CallSummaryState>[];
      final sub = polling.stream.listen(states.add);
      polling.add(
        CallSummaryOpened(
          callRecord(
            callJson(
              status: 'ongoing',
              answered: true,
              duration: 76,
              billedMinutes: 2,
              coinsCharged: 40,
            ),
          ),
          CallEndReason.connectionLost,
        ),
      );
      await _next(
        polling,
        (s) => s is CallSummaryReady && s.call.durationSeconds == 140,
      );
      await sub.cancel();
      expect(states.first, isA<CallSummaryRefreshing>());
      // Local numbers first, in place, while the server still says ongoing.
      final first = states[1] as CallSummaryReady;
      expect(first.call.durationSeconds, 76);
      expect(first.call.coinsCharged, 40);
      final last = states.last as CallSummaryReady;
      expect(last.call.status.name, 'ended');
      expect(last.call.billedMinutes, 3);
      expect(last.call.coinsCharged, 120);
      expect(last.reason, CallEndReason.connectionLost);
      expect(answers, 3);
    });

    test('skip posts to /rating/skip and finishes', () async {
      h.api.reply('POST', '/calls/5/rating/skip', 201, {
        'data': {
          'call': _ended(),
          'rating': {'can_rate': false, 'skipped': true},
        },
      });
      await openRatable();
      bloc.add(const CallSummarySkipRequested());
      final done =
          await _next(bloc, (s) => s is CallSummaryFinished)
              as CallSummaryFinished;
      expect(done.outcome, CallSummaryOutcome.skipped);
      expect(h.api.sent('POST', '/calls/5/rating/skip'), hasLength(1));
    });
  });

  group('ended snapshot', () {
    testWidgets('a call the server ends on a heartbeat keeps its answered '
        'state for the summary', (tester) async {
      final h = CallHarness();
      h.api.reply(
        'POST',
        '/calls/5/heartbeat',
        200,
        callBody(callJson(status: 'ended', answered: true, duration: 140)),
      );
      await h.acceptCall(tester);
      await tester.pump(const Duration(seconds: 16));
      final ended = h.state as ActiveCallEnded;
      expect(ended.call!.answeredAt, isNotNull);
      expect(ended.call!.durationSeconds, 140);
      await h.close(tester);
    });

    testWidgets('a local hang-up keeps the end answer from the server', (
      tester,
    ) async {
      final h = CallHarness();
      h.api.reply(
        'POST',
        '/calls/5/end',
        200,
        callBody(callJson(status: 'ended', answered: true, duration: 90)),
      );
      await h.acceptCall(tester);
      h.bloc.add(const ActiveCallHangUpRequested());
      await tester.pump(tick);
      await tester.pump(tick);
      final ended = h.state as ActiveCallEnded;
      expect(ended.call!.status.name, 'ended');
      expect(ended.call!.durationSeconds, 90);
      await h.close(tester);
    });
  });

  group('summary screen', () {
    late CallHarness h;
    late ScriptedActiveCallBloc active;
    late CallSummaryBloc summary;

    Future<void> pump(WidgetTester tester) async {
      tester.view.physicalSize = const Size(420, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      h = CallHarness();
      active = ScriptedActiveCallBloc(h, scriptedState());
      summary = callSummaryBlocFor(h.repository);
      addTearDown(() {
        active.close();
        summary.close();
        h.dispose();
      });
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        RepositoryProvider<MediaAuth>.value(
          value: testMediaAuth(),
          child: MultiBlocProvider(
            providers: [
              BlocProvider<ActiveCallBloc>.value(value: active),
              BlocProvider<CallSummaryBloc>.value(value: summary),
              BlocProvider<CallPipBloc>.value(value: h.pipBloc),
              BlocProvider<CallDockBloc>.value(value: h.dockBloc),
            ],
            child: MaterialApp(
              navigatorKey: navigator,
              theme: AppTheme.dark,
              locale: const Locale('en'),
              supportedLocales: const [Locale('en')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: const Text('home'),
            ),
          ),
        ),
      );
      unawaited(
        navigator.currentState!.push(
          MaterialPageRoute<void>(builder: (_) => const LiveCallPage()),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> endCall(
      WidgetTester tester, {
      CallEndReason? reason,
      String direction = 'outgoing',
      Map<String, Object?>? rating,
      Map<String, Object?>? earnings,
    }) async {
      _stubFinal(
        h,
        _ended(direction: direction, rating: rating, earnings: earnings),
      );
      active.show(
        ActiveCallEnded(
          call: callRecord(
            callJson(status: 'ongoing', direction: direction, answered: true),
          ),
          reason: reason,
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('an answered call ends on its summary: name, talk time, '
        'coins, reason; Done closes with no toast', (tester) async {
      await pump(tester);
      await endCall(
        tester,
        reason: CallEndReason.peerEnded,
        rating: {'can_rate': false},
      );
      expect(find.text('Ananya'), findsOneWidget);
      expect(find.text('Video call'), findsOneWidget);
      expect(find.text(_en.callsEndPeerEnded('Ananya')), findsOneWidget);
      expect(find.text('2m 20s'), findsOneWidget);
      expect(find.text('120 coins'), findsOneWidget);
      expect(find.text('3 minutes'), findsOneWidget);
      expect(find.byType(RatingStarsInput), findsNothing);

      await tester.tap(find.byKey(const ValueKey('call-summary-done')));
      await tester.pumpAndSettle();
      expect(find.byType(LiveCallPage), findsNothing);
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('the host sees what she earned and no rating prompt', (
      tester,
    ) async {
      await pump(tester);
      await endCall(
        tester,
        direction: 'incoming',
        earnings: {'amount': '30.00', 'total_amount': '45.00'},
      );
      expect(find.text('You earned'), findsOneWidget);
      expect(find.text('+₹45.00'), findsOneWidget);
      expect(find.text('Coins spent'), findsNothing);
      expect(find.byType(RatingStarsInput), findsNothing);
      expect(find.text('Skip'), findsNothing);
    });

    testWidgets('a call still shown as running in a stale snapshot ends on '
        'its summary', (tester) async {
      await pump(tester);
      _stubFinal(h, _ended(rating: {'can_rate': false}));
      active.show(
        ActiveCallEnded(
          call: callRecord(callJson(status: 'ongoing')),
          reason: CallEndReason.peerEnded,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Talk time'), findsOneWidget);
      expect(find.text('2m 20s'), findsOneWidget);
    });

    testWidgets('a new call while the summary shows is shown by the same '
        'page and is never hung up', (tester) async {
      await pump(tester);
      await endCall(tester, rating: {'can_rate': true});
      expect(find.text('Talk time'), findsOneWidget);

      active.show(const ActiveCallStarting(video: true, speakerOn: false));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Talk time'), findsNothing);
      expect(find.byKey(const ValueKey('call-summary-done')), findsNothing);
      expect(find.text('RINGING'), findsOneWidget);
      expect(find.byType(LiveCallPage), findsOneWidget);
      expect(active.hangUps, 0);

      // The new call failing to start closes the page, as for any call.
      active.show(
        const ActiveCallStartFailed(
          reason: CallStartFailureReason.other,
          video: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LiveCallPage), findsNothing);
      expect(active.hangUps, 0);
    });

    testWidgets('a call that never connected keeps toast and pop', (
      tester,
    ) async {
      await pump(tester);
      active.show(
        ActiveCallEnded(
          call: callRecord(callJson(status: 'missed')),
          reason: CallEndReason.noAnswer,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LiveCallPage), findsNothing);
      expect(find.text('Talk time'), findsNothing);
      expect(
        find.text(_en.callsSessionNoAnswerMessage('Ananya')),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    });

    testWidgets('the caller rates: submit stays off until a star is picked', (
      tester,
    ) async {
      await pump(tester);
      h.api.reply('POST', '/calls/5/rating', 201, {
        'data': {'call': _ended()},
      });
      await endCall(tester, rating: {'can_rate': true});
      expect(find.text('How was your call with Ananya?'), findsOneWidget);
      expect(find.byKey(const ValueKey('call-summary-done')), findsNothing);
      Finder submit() => find.byKey(const ValueKey('call-rating-submit'));
      // Disabled: a tap sends nothing.
      await tester.tap(submit());
      await tester.pump();
      expect(h.api.sent('POST', '/calls/5/rating'), isEmpty);

      await tester.tap(find.byKey(const ValueKey('rating-star-4')));
      await tester.pump();
      await tester.enterText(
        find.byKey(const ValueKey('call-rating-comment')),
        'Great talk',
      );
      await tester.tap(submit());
      await tester.pumpAndSettle();
      expect(h.api.sent('POST', '/calls/5/rating').single.json, {
        'stars': 4,
        'comment': 'Great talk',
      });
      expect(find.text('Thanks for your rating.'), findsOneWidget);
      expect(find.byType(LiveCallPage), findsNothing);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    });

    testWidgets('stars are accessible: 48 dp targets with labels', (
      tester,
    ) async {
      await pump(tester);
      await endCall(tester, rating: {'can_rate': true});
      for (var i = 1; i <= 5; i++) {
        final size = tester.getSize(find.byKey(ValueKey('rating-star-$i')));
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      }
      expect(find.bySemanticsLabel('1 star'), findsOneWidget);
      expect(find.bySemanticsLabel('5 stars'), findsOneWidget);
      expect(find.text('0/300'), findsOneWidget);
    });

    testWidgets('Skip closes without a toast', (tester) async {
      await pump(tester);
      h.api.reply('POST', '/calls/5/rating/skip', 201, {
        'data': {'call': _ended()},
      });
      await endCall(tester, rating: {'can_rate': true});
      await tester.tap(find.byKey(const ValueKey('call-rating-skip')));
      await tester.pumpAndSettle();
      expect(h.api.sent('POST', '/calls/5/rating/skip'), hasLength(1));
      expect(find.byType(LiveCallPage), findsNothing);
      expect(find.text('Thanks for your rating.'), findsNothing);
    });

    testWidgets('a refused comment shows the server error under the field', (
      tester,
    ) async {
      await pump(tester);
      h.api.reply('POST', '/calls/5/rating', 422, {
        'message': 'Invalid',
        'errors': {
          'comment': ['Please do not share contact details.'],
        },
      });
      await endCall(tester, rating: {'can_rate': true});
      await tester.tap(find.byKey(const ValueKey('rating-star-2')));
      await tester.pump();
      await tester.enterText(
        find.byKey(const ValueKey('call-rating-comment')),
        'call 9999999999',
      );
      await tester.tap(find.byKey(const ValueKey('call-rating-submit')));
      await tester.pumpAndSettle();
      expect(find.text('Please do not share contact details.'), findsOneWidget);
      expect(find.byType(LiveCallPage), findsOneWidget);
    });

    testWidgets('editing the comment clears its server error at once', (
      tester,
    ) async {
      await pump(tester);
      h.api.reply('POST', '/calls/5/rating', 422, {
        'message': 'Invalid',
        'errors': {
          'comment': ['Please do not share contact details.'],
        },
      });
      await endCall(tester, rating: {'can_rate': true});
      await tester.tap(find.byKey(const ValueKey('rating-star-2')));
      await tester.pump();
      final comment = find.byKey(const ValueKey('call-rating-comment'));
      await tester.enterText(comment, 'call 9999999999');
      await tester.tap(find.byKey(const ValueKey('call-rating-submit')));
      await tester.pumpAndSettle();
      expect(fieldErrorText(tester, comment), isNotNull);

      await tester.enterText(comment, 'call 99999999999');
      await tester.pump();
      expect(find.text('Please do not share contact details.'), findsNothing);
      expect(fieldErrorText(tester, comment), isNull);
    });

    testWidgets('409 closes quietly', (tester) async {
      await pump(tester);
      h.api.reply('POST', '/calls/5/rating', 409, {
        'message': 'You already rated or skipped this call.',
      });
      await endCall(tester, rating: {'can_rate': true});
      await tester.tap(find.byKey(const ValueKey('rating-star-5')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('call-rating-submit')));
      await tester.pumpAndSettle();
      expect(find.byType(LiveCallPage), findsNothing);
      expect(
        find.text('You already rated or skipped this call.'),
        findsNothing,
      );
      expect(find.text('Thanks for your rating.'), findsNothing);
    });
  });
}
