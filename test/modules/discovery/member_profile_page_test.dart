// The member profile page: background, photo card, content and the action
// pills for each viewer role.
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/discovery/member_profile/presentation/bloc/member_profile_event.dart';
import 'package:luvzy_app/modules/discovery/member_profile/presentation/pages/member_profile_page.dart';

import '../../fakes/chat/chat_kit.dart' show pumpUntil;
import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/discovery/discovery_kit.dart';
import '../../fakes/support/module_test_kit.dart';

final _en = appText;

Future<FakeHttpAdapter> _pump(
  WidgetTester tester, {
  required String role,
  Map<String, Object?>? member,
  Size? size,
  double textScale = 1,
  bool liked = false,
  bool interestSent = false,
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
  kit.adapter
    ..reply('GET', '/home/profiles/1', 200, {
      'data':
          member ?? memberJson(1, 'Mira', role: role == 'boy' ? 'girl' : 'boy'),
      'liked': liked,
      'interest_sent': interestSent,
    })
    ..reply('PUT', '/home/interactions/1', 200, {'active': true});
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await discovery.dispose();
    await kit.dispose();
  });
  await pumpRouted(
    tester,
    mediaAuth: discovery.mediaAuth,
    initial: AppRoutes.memberProfileFor(1),
    routes: [
      GoRoute(
        path: AppRoutes.memberProfile,
        builder: (context, state) => Scaffold(
          body: MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: BlocProvider(
              create: (_) =>
                  discovery.memberBloc(1)..add(const MemberProfileStarted()),
              child: const MemberProfilePage(),
            ),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.thread,
        builder: (context, state) => const Text('page-thread'),
      ),
      stubRoute(AppRoutes.explore, 'page-explore'),
    ],
  );
  return kit.adapter;
}

double _top(WidgetTester tester, String label) =>
    tester.getTopLeft(find.text(label)).dy;

void main() {
  testWidgets('a girl whose Home heart saved a like sees Undo interest, and '
      'undoing withdraws that like', (tester) async {
    final adapter = await _pump(tester, role: 'girl', liked: true);
    expect(find.text(_en.discoveryProfileUndoInterest), findsOneWidget);
    expect(find.text(_en.discoveryProfileSendInterest), findsNothing);

    await tester.tap(find.text(_en.discoveryProfileUndoInterest));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final sent = adapter.sent('PUT', '/home/interactions/1').toList();
    expect(sent, hasLength(1));
    expect(sent.single.json, {'type': 'like', 'active': false});
    expect(find.text(_en.discoveryProfileSendInterest), findsOneWidget);
  });

  testWidgets('an existing like or interest shows at once: Liked with a '
      'filled heart, or Undo interest', (tester) async {
    await _pump(tester, role: 'boy', liked: true);
    expect(find.text(_en.discoveryProfileLiked), findsOneWidget);
    expect(find.text(_en.discoveryProfileLike), findsNothing);
    expect(find.byIcon(Icons.favorite), findsOneWidget);
    // Message uses the round message icon, as on the website.
    expect(find.byIcon(LucideIcons.messageCircle), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    await _pump(tester, role: 'girl', interestSent: true);
    expect(find.text(_en.discoveryProfileUndoInterest), findsOneWidget);
    expect(find.text(_en.discoveryProfileSendInterest), findsNothing);
  });

  testWidgets('a boy sees Like, Video, Audio, Message, Report in '
      'order over the background', (tester) async {
    final adapter = await _pump(tester, role: 'boy');
    expect(find.text('Mira, 26'), findsOneWidget);
    expect(find.text(_en.discoveryProfileVerified), findsOneWidget);
    expect(find.text('Music'), findsOneWidget);

    final order = [
      _en.discoveryProfileLike,
      _en.discoveryProfileVideoIntro,
      _en.discoveryProfileAudioCall,
      _en.discoveryProfileMessage,
      _en.discoveryProfileReportOrBlock,
    ];
    for (final label in order) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    // Two columns: Like and Video share a row, Audio and Message the next;
    // Report is below everything.
    // The test font is wide, so a label may wrap: compare roughly.
    expect(_top(tester, order[0]), closeTo(_top(tester, order[1]), 25));
    expect(_top(tester, order[2]), closeTo(_top(tester, order[3]), 25));
    expect(_top(tester, order[3]), lessThan(_top(tester, order[4])));
    // There is no Follow option any more.
    expect(find.text('Follow'), findsNothing);
    expect(find.text('Following'), findsNothing);

    // Like sends the interaction and flips to Liked.
    await tester.tap(find.text(_en.discoveryProfileLike));
    await pumpUntil(
      tester,
      () => adapter.sent('PUT', '/home/interactions/1').isNotEmpty,
    );
    await tester.pumpAndSettle();
    expect(find.text(_en.discoveryProfileLiked), findsOneWidget);

    // Report or block opens the choice sheet.
    await tester.tap(find.text(_en.discoveryProfileReportOrBlock));
    await tester.pumpAndSettle();
    expect(find.text(_en.discoveryProfileReportTitle), findsOneWidget);
  });

  testWidgets('Message opens the conversation', (tester) async {
    await _pump(tester, role: 'boy');
    await tester.tap(find.text(_en.discoveryProfileMessage));
    await tester.pumpAndSettle();
    expect(find.text('page-thread'), findsOneWidget);
  });

  // The button starts the same confirmed, paid video call as the website's
  // "Video Call" button (confirmation and charging: call_flow_test.dart), so
  // it says so instead of "Video intro".
  testWidgets('the video button is labelled Video call', (tester) async {
    await _pump(tester, role: 'boy');
    expect(_en.discoveryProfileVideoIntro, 'Video call');
    expect(find.text('Video call'), findsOneWidget);
    expect(find.text('Video intro'), findsNothing);
  });

  testWidgets('the back button still leaves the page', (tester) async {
    await _pump(tester, role: 'boy');
    await tester.tap(find.text(_en.discoveryProfileBack));
    await tester.pumpAndSettle();
    expect(find.text('page-explore'), findsOneWidget);
  });

  testWidgets('a girl sees Send interest, Message, Report and no '
      'calls', (tester) async {
    final adapter = await _pump(tester, role: 'girl');
    expect(find.text(_en.discoveryProfileSendInterest), findsOneWidget);
    expect(find.text(_en.discoveryProfileMessage), findsOneWidget);
    expect(find.text(_en.discoveryProfileReportOrBlock), findsOneWidget);
    expect(find.text(_en.discoveryProfileVideoIntro), findsNothing);
    expect(find.text(_en.discoveryProfileAudioCall), findsNothing);
    expect(find.text(_en.discoveryProfileLike), findsNothing);

    await tester.tap(find.text(_en.discoveryProfileSendInterest));
    await pumpUntil(
      tester,
      () => adapter.sent('PUT', '/home/interactions/1').isNotEmpty,
    );
    await tester.pumpAndSettle();
    expect(find.text(_en.discoveryProfileUndoInterest), findsOneWidget);
  });

  for (final role in const ['boy', 'girl']) {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('no overflow at 320 dp, text scale $scale ($role viewer)', (
        tester,
      ) async {
        await _pump(
          tester,
          role: role,
          size: const Size(320, 1600),
          textScale: scale,
        );
        expect(find.text(_en.discoveryProfileReportOrBlock), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
