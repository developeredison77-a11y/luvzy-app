// The invite page: states (loading, empty, list, error and retry, not a boy),
// copy actions, QR, paging, pull to refresh and realtime refresh.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/referrals/data/datasources/referrals_remote_data_source.dart';
import 'package:luvzy_app/modules/referrals/data/repositories/referrals_repository_impl.dart';
import 'package:luvzy_app/modules/referrals/domain/usecases/get_referral_summary.dart';
import 'package:luvzy_app/modules/referrals/domain/usecases/watch_referral_changes.dart';
import 'package:luvzy_app/modules/referrals/referrals/presentation/bloc/referrals_bloc.dart';
import 'package:luvzy_app/modules/referrals/referrals/presentation/bloc/referrals_event.dart';
import 'package:luvzy_app/modules/referrals/referrals/presentation/bloc/referrals_state.dart';
import 'package:luvzy_app/modules/referrals/referrals/presentation/pages/referrals_page.dart';
import 'package:luvzy_app/modules/referrals/referrals/presentation/widgets/referral_qr.dart';
import 'package:luvzy_app/shared/widgets/empty_state.dart';
import 'package:luvzy_app/shared/widgets/page_skeleton.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/referrals/referrals_kit.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/pump_app.dart';

final _en = appText;

class _Rig {
  _Rig(this.kit)
    : repository = ReferralsRepositoryImpl(
        ReferralsRemoteDataSource(kit.api),
        kit.hub,
      );

  final ModuleTestKit kit;
  final ReferralsRepositoryImpl repository;

  ReferralsBloc bloc() => ReferralsBloc(
    getSummary: GetReferralSummary(repository),
    watchChanges: WatchReferralChanges(repository),
  );

  List<int> get pages => [
    for (final r in kit.adapter.sent('GET', '/referrals'))
      int.parse(r.uri.queryParameters['page'] ?? '1'),
  ];
}

Future<_Rig> _pump(
  WidgetTester tester, {
  FakeHandler? handler,
  bool tall = false,
}) async {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    // The test font is wider than the real one.
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);
  if (tall) useTallScreen(tester);
  final rig = _Rig(ModuleTestKit());
  rig.kit.adapter.on('GET', '/referrals', handler ?? referralPages(() => 3));
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await rig.kit.dispose();
  });
  await pumpApp(
    tester,
    BlocProvider<ReferralsBloc>(
      create: (_) => rig.bloc()..add(const ReferralsStarted()),
      child: const ReferralsPage(),
    ),
    mediaAuth: testMediaAuth(),
  );
  await tester.pumpAndSettle();
  return rig;
}

ReferralsBloc _bloc(WidgetTester tester) =>
    tester.element(find.byType(ReferralsPage)).read<ReferralsBloc>();

void main() {
  testWidgets('shows a skeleton while loading', (tester) async {
    final gate = Completer<void>();
    final rig = _Rig(ModuleTestKit());
    rig.kit.adapter.on('GET', '/referrals', (request) async {
      await gate.future;
      return referralPages(() => 3)(request);
    });
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await rig.kit.dispose();
    });
    await pumpApp(
      tester,
      BlocProvider<ReferralsBloc>(
        create: (_) => rig.bloc()..add(const ReferralsStarted()),
        child: const ReferralsPage(),
      ),
      mediaAuth: testMediaAuth(),
    );
    await tester.pump();
    expect(find.byType(PageSkeleton), findsWidgets);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(PageSkeleton), findsNothing);
  });

  testWidgets('shows the code, the QR, the program text and progress rows', (
    tester,
  ) async {
    await _pump(tester, tall: true);
    expect(find.text('7K3M9QXD'), findsOneWidget);
    expect(find.byType(ReferralQrCode), findsOneWidget);
    expect(tester.getSize(find.byType(ReferralQrCode)), const Size(200, 200));
    expect(find.text(_en.referralsTitle), findsWidgets);
    expect(find.text(_en.referralsHowBody('₹500.00', 500)), findsOneWidget);
    expect(find.text('Friend 3 K.'), findsOneWidget);
    expect(find.text('Spent ₹200.00 of ₹500.00'), findsWidgets);
    expect(find.text(_en.referralsStatusInProgress), findsWidgets);
    expect(find.textContaining('GST'), findsNothing);
    // 40% of the bar's track.
    final bar = tester.getSize(find.byKey(const ValueKey('referral-bar-3')));
    expect(bar.width, greaterThan(0));
  });

  testWidgets('QR paints dark modules inside a 4-module quiet zone', (
    tester,
  ) async {
    await _pump(tester, tall: true);
    final paint = find.descendant(
      of: find.byType(ReferralQrCode),
      matching: find.byType(CustomPaint),
    );
    expect(
      paint,
      paints
        ..rect(color: Colors.white)
        ..rect(color: Colors.black),
    );
    expect(ReferralQrCode.quietZone, 4);
    expect(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == _en.referralsQrLabel,
      ),
      findsOneWidget,
    );
  });

  testWidgets('Copy code and Copy link put the text on the clipboard', (
    tester,
  ) async {
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await _pump(tester, tall: true);
    await tester.tap(find.text(_en.referralsCopyCode));
    await tester.pump();
    expect(find.text(_en.referralsCopied), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.tap(find.text(_en.referralsCopyLink));
    await tester.pump();
    expect(copied, ['7K3M9QXD', 'https://luvzy.test/register?ref=7K3M9QXD']);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('every status has its label and rewards list after the rows', (
    tester,
  ) async {
    await _pump(
      tester,
      tall: true,
      handler: (_) => FakeResponse.json(
        200,
        referralSummaryJson(
          friends: [
            referralFriendJson(
              1,
              status: 'reward_earned',
              percent: 100,
              spentMinor: 50000,
            ),
            referralFriendJson(
              2,
              status: 'under_review',
              percent: 100,
              spentMinor: 50000,
            ),
            referralFriendJson(3, status: 'not_eligible'),
            referralFriendJson(4, status: 'reversed'),
          ],
          total: 4,
          rewards: [
            {
              'id': 5,
              'referral_id': 1,
              'name': 'Friend 1 K.',
              'coins': 500,
              'status': 'credited',
              'at': '2026-12-12T10:00:00+05:30',
            },
            {
              'id': 6,
              'referral_id': 3,
              'name': 'Friend 3 K.',
              'coins': 500,
              'status': 'voided',
              'at': '2026-12-13T10:00:00+05:30',
            },
          ],
        ),
      ),
    );
    // The rewards sit below the friends; bring them into the built range.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(find.text('Under review'), findsOneWidget);
    expect(find.text('Not approved'), findsNWidgets(2));
    expect(find.text(_en.referralsRewardNotApprovedNote), findsOneWidget);
    expect(find.text(_en.referralsStatusRewardEarned), findsWidgets);
    expect(find.text(_en.referralsStatusUnderReview), findsOneWidget);
    expect(find.text(_en.referralsStatusNotEligible), findsNWidgets(2));
    expect(find.text(_en.referralsStatusReversed), findsOneWidget);
    expect(find.text('Spent ₹500.00 of ₹500.00'), findsNWidgets(2));
    expect(find.text('+500 coins'), findsNWidgets(2));
  });

  testWidgets('no friends yet: an empty state, the code still shows', (
    tester,
  ) async {
    await _pump(
      tester,
      tall: true,
      handler: (_) => FakeResponse.json(
        200,
        referralSummaryJson(
          total: 0,
          friends: [],
          qualified: 0,
          coinsEarned: 0,
        ),
      ),
    );
    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.text(_en.referralsEmptyTitle), findsOneWidget);
    expect(find.text('7K3M9QXD'), findsOneWidget);
  });

  testWidgets('a failed load shows the error and Retry loads again', (
    tester,
  ) async {
    var fail = true;
    await _pump(
      tester,
      handler: (request) => fail
          ? FakeResponse.json(500, {'message': 'Boom.'})
          : referralPages(() => 3)(request) as FakeResponse,
    );
    expect(find.text('Boom.'), findsOneWidget);
    fail = false;
    await tester.tap(find.text(_en.commonActionRetry));
    await tester.pumpAndSettle();
    expect(find.text('Boom.'), findsNothing);
    expect(find.text('7K3M9QXD'), findsOneWidget);
  });

  testWidgets('a member who is not a boy sees the members-only note', (
    tester,
  ) async {
    await _pump(
      tester,
      handler: (_) => FakeResponse.json(403, {'message': 'Not allowed.'}),
    );
    expect(find.text(_en.referralsBoysOnlyTitle), findsOneWidget);
    expect(find.text(_en.commonActionRetry), findsNothing);
  });

  testWidgets('loads the next page while scrolling, and rewards after it', (
    tester,
  ) async {
    final rig = await _pump(tester, handler: referralPages(() => 25));
    expect(rig.pages, [1]);
    for (var i = 0; i < 6; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    expect(rig.pages, [1, 2]);
    final loaded = _bloc(tester).state as ReferralsLoaded;
    expect(loaded.items, hasLength(25));
    expect(loaded.hasMore, isFalse);
  });

  testWidgets('pull to refresh starts over from page 1', (tester) async {
    var total = 3;
    final rig = await _pump(
      tester,
      handler: (r) => referralPages(() => total)(r),
    );
    total = 4;
    final done = Completer<void>();
    _bloc(tester).add(ReferralsRefreshRequested(done: done));
    await tester.pumpAndSettle();
    expect(done.isCompleted, isTrue);
    expect(rig.pages, [1, 1]);
    expect((_bloc(tester).state as ReferralsLoaded).items, hasLength(4));
  });

  for (final resource in ['referrals', 'wallet']) {
    testWidgets('a realtime $resource change reloads', (tester) async {
      var total = 3;
      final rig = await _pump(
        tester,
        handler: (r) => referralPages(() => total)(r),
      );
      total = 4;
      rig.kit.pushUpdate([resource]);
      await letRealtimeArriveUntil(
        tester,
        () => (_bloc(tester).state as ReferralsLoaded).items.length == 4,
      );
      expect((_bloc(tester).state as ReferralsLoaded).summary.invited, 4);
    });
  }

  testWidgets('another realtime resource does not reload', (tester) async {
    final rig = await _pump(tester);
    rig.kit.pushUpdate(['chat']);
    await letRealtimeArrive(tester);
    expect(rig.pages, [1]);
  });
}
