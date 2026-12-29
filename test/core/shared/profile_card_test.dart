import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:luvzy_app/shared/widgets/profile_card/profile_card.dart';
import 'package:luvzy_app/shared/widgets/profile_card/profile_card_grid.dart';
import 'package:luvzy_app/shared/widgets/profile_card/profile_card_skeleton.dart';
import 'package:luvzy_app/shared/widgets/skeletons.dart';

import '../../helpers/app_fonts.dart';
import '../../helpers/pump_app.dart';

const _longName = 'Alexandrina Montgomery-Smith, 29';

ProfileCardAction _action(
  ProfileCardActionKind kind, {
  VoidCallback? onPressed,
  String? label,
  bool busy = false,
  bool active = false,
}) => ProfileCardAction(
  kind: kind,
  key: ValueKey('act-${kind.name}'),
  tooltip: 'tip-${kind.name}',
  onPressed: onPressed,
  label: label,
  busy: busy,
  active: active,
);

void _noop() {}

Widget _skeletonCard(BuildContext context, int index) =>
    ProfileCard(name: 'Name', title: 'Name, 2$index', actions: _three());

List<ProfileCardAction> _three() => [
  _action(ProfileCardActionKind.video, onPressed: _noop),
  _action(ProfileCardActionKind.audio, onPressed: _noop),
  _action(ProfileCardActionKind.chat, onPressed: _noop),
];

const _favourite = ProfileCardFavourite(
  key: ValueKey('fav'),
  tooltip: 'Like',
  onPressed: _noop,
);

/// Pumps [child] [width] wide at [scale] text size on a tall surface.
Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  double width = 390,
  double scale = 1.0,
}) async {
  tester.view.physicalSize = Size(width, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await pumpApp(
    tester,
    Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: Align(alignment: Alignment.topLeft, child: child),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    Skeletons.animate = false;
  });

  testWidgets('draws only what is given', (tester) async {
    await _pump(
      tester,
      const SizedBox(
        width: 180,
        child: ProfileCard(name: 'Aadhya', title: 'Aadhya, 27'),
      ),
    );
    expect(find.text('Aadhya, 27'), findsOneWidget);
    expect(find.text('Online'), findsNothing);
    expect(find.byIcon(Icons.verified_rounded), findsNothing);
    expect(find.byType(IconButton), findsNothing);
    expect(find.byType(OutlinedButton), findsNothing);
    expect(find.byIcon(Icons.favorite_border_rounded), findsNothing);
  });

  testWidgets('shows the pill, heart, badge, details and actions', (
    tester,
  ) async {
    await _pump(
      tester,
      ProfileCard(
        name: 'Aadhya',
        title: 'Aadhya, 27',
        width: 200,
        online: true,
        verified: true,
        favourite: _favourite,
        actions: _three(),
        details: const [ProfileCardDetail('Kochi')],
      ),
    );
    expect(find.text('Online'), findsOneWidget);
    expect(find.byIcon(Icons.verified_rounded), findsOneWidget);
    expect(find.byKey(const ValueKey('fav')), findsOneWidget);
    expect(find.text('Kochi'), findsOneWidget);
    for (final kind in ['video', 'audio', 'chat']) {
      expect(find.byKey(ValueKey('act-$kind')), findsOneWidget);
    }
  });

  testWidgets('keys land on the IconButtons', (tester) async {
    await _pump(
      tester,
      ProfileCard(
        name: 'A',
        title: 'A, 20',
        width: 200,
        favourite: _favourite,
        actions: _three(),
      ),
    );
    for (final key in ['fav', 'act-video', 'act-audio', 'act-chat']) {
      expect(tester.widget(find.byKey(ValueKey(key))), isA<IconButton>());
    }
  });

  testWidgets('verified badge is a sibling of the title, not inside it', (
    tester,
  ) async {
    await _pump(
      tester,
      const ProfileCard(name: 'A', title: 'A, 20', width: 200, verified: true),
    );
    final title = tester.getRect(find.text('A, 20'));
    final badge = tester.getRect(find.byIcon(Icons.verified_rounded));
    expect(badge.left, greaterThanOrEqualTo(title.right));
    expect(
      find.descendant(of: find.byType(Text), matching: find.byType(Icon)),
      findsNothing,
    );
  });

  testWidgets('actions keep video, audio, chat order', (tester) async {
    await _pump(
      tester,
      ProfileCard(
        name: 'A',
        title: 'A, 20',
        width: 200,
        actions: [
          _action(ProfileCardActionKind.chat, onPressed: _noop),
          _action(ProfileCardActionKind.video, onPressed: _noop),
          _action(ProfileCardActionKind.audio, onPressed: _noop),
        ],
      ),
    );
    double left(String kind) =>
        tester.getTopLeft(find.byKey(ValueKey('act-$kind'))).dx;
    expect(left('video'), lessThan(left('audio')));
    expect(left('audio'), lessThan(left('chat')));
  });

  testWidgets(
    'the chat action uses the round message icon (as on the website)',
    (tester) async {
      await _pump(
        tester,
        ProfileCard(
          name: 'A',
          title: 'A, 20',
          width: 200,
          actions: [_action(ProfileCardActionKind.chat, onPressed: _noop)],
        ),
      );
      expect(find.byIcon(LucideIcons.messageCircle), findsOneWidget);
      expect(find.byIcon(Icons.chat_bubble_outline_rounded), findsNothing);
    },
  );

  testWidgets('a null onPressed disables the button', (tester) async {
    await _pump(
      tester,
      ProfileCard(
        name: 'A',
        title: 'A, 20',
        width: 200,
        favourite: const ProfileCardFavourite(
          key: ValueKey('fav'),
          tooltip: 'Like',
          onPressed: null,
        ),
        actions: [_action(ProfileCardActionKind.chat)],
      ),
    );
    expect(
      tester.widget<IconButton>(find.byKey(const ValueKey('fav'))).onPressed,
      isNull,
    );
    expect(
      tester
          .widget<TextButton>(find.byKey(const ValueKey('act-chat')))
          .onPressed,
      isNull,
    );
  });

  testWidgets('the video button is filled with a gradient, others are not', (
    tester,
  ) async {
    await _pump(
      tester,
      ProfileCard(name: 'A', title: 'A, 20', width: 200, actions: _three()),
    );
    bool hasGradient(String kind) => tester
        .widgetList<DecoratedBox>(
          find.descendant(
            of: find.byKey(ValueKey('act-$kind')),
            matching: find.byType(DecoratedBox),
          ),
        )
        .any((box) => (box.decoration as BoxDecoration).gradient != null);
    expect(hasGradient('video'), isTrue);
    expect(hasGradient('audio'), isFalse);
    expect(hasGradient('chat'), isFalse);
  });

  testWidgets('the interest pill keeps its label on one line, no scaling', (
    tester,
  ) async {
    await _pump(
      tester,
      ProfileCard(
        name: 'A',
        title: 'A, 20',
        width: 220,
        actions: [
          _action(
            ProfileCardActionKind.interest,
            label: 'Interest',
            onPressed: _noop,
          ),
          _action(ProfileCardActionKind.chat, onPressed: _noop),
        ],
      ),
    );
    final label = tester.widget<Text>(find.text('Interest'));
    expect(label.maxLines, 1);
    expect(label.overflow, TextOverflow.ellipsis);
    expect(label.softWrap, isFalse);
    expect(find.byType(FittedBox), findsNothing);
    expect(find.byType(OutlinedButton), findsOneWidget);
  });

  testWidgets('the interest pill keeps a margin from the card edge', (
    tester,
  ) async {
    await _pump(
      tester,
      ProfileCard(
        name: 'A',
        title: 'A, 20',
        width: 220,
        actions: [
          _action(
            ProfileCardActionKind.interest,
            label: 'Interest',
            onPressed: _noop,
          ),
          _action(ProfileCardActionKind.chat, onPressed: _noop),
        ],
      ),
    );
    final card = tester.getTopLeft(find.byType(ProfileCard)).dx;
    final pill = tester.getTopLeft(find.byType(OutlinedButton)).dx;
    expect(pill - card, greaterThanOrEqualTo(10));
  });

  for (final scale in const [1.0, 2.0]) {
    testWidgets('too narrow for the label: a round heart at x$scale', (
      tester,
    ) async {
      var pressed = 0;
      await _pump(
        tester,
        ProfileCard(
          name: 'A',
          title: 'A, 20',
          width: 138,
          actions: [
            ProfileCardAction(
              kind: ProfileCardActionKind.interest,
              key: const ValueKey('act-interest'),
              tooltip: 'Interest',
              label: 'Interest',
              fitLabels: const ['Interested', 'Interest'],
              onPressed: () => pressed++,
            ),
            _action(ProfileCardActionKind.chat, onPressed: _noop),
          ],
        ),
        scale: scale,
      );
      expect(tester.takeException(), isNull);
      // No clipped "Int…": the label moves to the tooltip.
      expect(find.text('Interest'), findsNothing);
      expect(find.byType(OutlinedButton), findsNothing);
      final heart = find.byKey(const ValueKey('act-interest'));
      expect(tester.widget<IconButton>(heart).tooltip, 'Interest');
      expect(tester.getSize(heart), const Size(48, 48));
      await tester.tap(heart);
      expect(pressed, 1);
    });
  }

  testWidgets('the pill keeps its shape across labels (fitLabels)', (
    tester,
  ) async {
    // Wide enough for "Interest" but not for "Interested a lot": the
    // longest possible label decides, so a toggle never changes the shape.
    await _pump(
      tester,
      ProfileCard(
        name: 'A',
        title: 'A, 20',
        width: 170,
        actions: [
          ProfileCardAction(
            kind: ProfileCardActionKind.interest,
            key: const ValueKey('act-interest'),
            tooltip: 'Interest',
            label: 'Interest',
            fitLabels: const ['Interested a lot'],
            onPressed: _noop,
          ),
          _action(ProfileCardActionKind.chat, onPressed: _noop),
        ],
      ),
    );
    expect(find.byType(OutlinedButton), findsNothing);
    expect(find.byKey(const ValueKey('act-interest')), findsOneWidget);
  });

  testWidgets('a busy interest pill shows a spinner and is disabled', (
    tester,
  ) async {
    await _pump(
      tester,
      ProfileCard(
        name: 'A',
        title: 'A, 20',
        width: 200,
        actions: [
          _action(
            ProfileCardActionKind.interest,
            label: 'Interest',
            onPressed: _noop,
            busy: true,
          ),
        ],
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester
          .widget<OutlinedButton>(find.byKey(const ValueKey('act-interest')))
          .onPressed,
      isNull,
    );
  });

  testWidgets('the whole card opens when it has no actions', (tester) async {
    var opened = 0;
    await _pump(
      tester,
      ProfileCard(
        name: 'A',
        title: 'A, 20',
        width: 200,
        onOpen: () => opened++,
        details: const [ProfileCardDetail('Kochi')],
      ),
    );
    await tester.tap(find.byType(ProfileCard));
    await tester.tap(find.text('Kochi'));
    expect(opened, 2);
  });

  testWidgets('with actions only the photo opens', (tester) async {
    var opened = 0;
    var chats = 0;
    await _pump(
      tester,
      ProfileCard(
        name: 'A',
        title: 'A, 20',
        width: 200,
        onOpen: () => opened++,
        actions: [
          _action(ProfileCardActionKind.chat, onPressed: () => chats++),
        ],
      ),
    );
    await tester.tap(find.text('A, 20'));
    await tester.tap(find.byKey(const ValueKey('act-chat')));
    expect(opened, 1);
    expect(chats, 1);
  });

  testWidgets('the photo is a button labelled for screen readers', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      ProfileCard(
        name: 'A',
        title: 'A, 20',
        width: 200,
        onOpen: _noop,
        actions: [_action(ProfileCardActionKind.chat, onPressed: _noop)],
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Open A, 20')),
      matchesSemantics(label: 'Open A, 20', isButton: true, hasTapAction: true),
    );
    handle.dispose();
  });

  testWidgets('openLabel replaces the default label', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      const ProfileCard(
        name: 'A',
        title: 'A, 20',
        width: 200,
        openLabel: 'Open the liked card',
      ),
    );
    expect(find.bySemanticsLabel('Open the liked card'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('a long name is cut but the age and badge stay at 320', (
    tester,
  ) async {
    // A 2-column grid cell at 320 wide.
    const cell = (320 - 44) / 2;
    for (final scale in [1.0, 1.3, 2.0]) {
      await _pump(
        tester,
        ProfileCard(
          name: 'Rohan Deshpande-Kulkarni',
          title: 'Rohan Deshpande-Kulkarni, 31',
          age: 31,
          width: cell,
          online: true,
          verified: true,
          favourite: _favourite,
          actions: _three(),
        ),
        width: 320,
        scale: scale,
      );
      expect(tester.takeException(), isNull);
      expect(find.text(', 31'), findsOneWidget, reason: 'x$scale');
      expect(find.byIcon(Icons.verified_rounded), findsOneWidget);
      final ageBox = tester.getRect(find.text(', 31'));
      final badge = tester.getRect(find.byIcon(Icons.verified_rounded));
      final card = tester.getRect(find.byType(ProfileCard));
      expect(ageBox.right, lessThanOrEqualTo(badge.left + .01));
      expect(badge.right, lessThanOrEqualTo(card.right));
      // Only the name is ellipsized: the whole line fits the photo.
      final name = find.text('Rohan Deshpande-Kulkarni');
      expect(
        tester.getRect(name).right,
        lessThanOrEqualTo(ageBox.left + .01),
        reason: 'x$scale',
      );
      // ", 31" follows the "…" directly, with no gap.
      expect(
        ageBox.left - tester.getRect(name).right,
        lessThanOrEqualTo(2),
        reason: 'x$scale',
      );
      expect(find.text('Rohan Deshpande-Kulkarni, 31'), findsNothing);
    }
  });

  testWidgets('the screen reader label keeps the whole title', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      const ProfileCard(name: 'Mira', title: 'Mira, 26', age: 26, width: 200),
    );
    expect(find.bySemanticsLabel('Mira, 26'), findsOneWidget);
    handle.dispose();
  });

  // 158: the narrowest strip card. 154: a 2-column grid cell on a 360 dp
  // phone ((360 - 40 - 12) / 2).
  for (final width in const [154.0, 158.0]) {
    testWidgets(
      'the photo is flush with the card and actions fit one row at $width',
      (tester) async {
        await _pump(
          tester,
          ProfileCard(
            name: 'A',
            title: 'A, 20',
            width: width,
            actions: _three(),
          ),
        );
        final card = tester.getRect(find.byType(ProfileCard));
        final photo = tester.getRect(find.byType(AspectRatio).first);
        expect(photo.top - card.top, ProfileCardMetrics.border);
        expect(photo.left - card.left, ProfileCardMetrics.border);
        expect(card.right - photo.right, ProfileCardMetrics.border);
        final video = tester.getTopLeft(
          find.byKey(const ValueKey('act-video')),
        );
        final chat = tester.getTopLeft(find.byKey(const ValueKey('act-chat')));
        expect(chat.dy, video.dy);
        expect(ProfileCardMetrics.buttonsPerRow(width), 3);
      },
    );
  }

  group('layout', () {
    final variants = <String, ProfileCard Function(double width)>{
      'strip, 3 actions': (w) => ProfileCard(
        name: 'Aadhya',
        title: 'Aadhya Nair, 27',
        width: 164,
        online: true,
        verified: true,
        favourite: _favourite,
        actions: _three(),
      ),
      'narrow cell, 3 actions': (w) => ProfileCard(
        name: 'Aadhya',
        title: 'Aadhya Nair, 27',
        width: (w - 44) / 2,
        online: true,
        verified: true,
        favourite: _favourite,
        actions: _three(),
      ),
      'interest + chat': (w) => ProfileCard(
        name: 'Aadhya',
        title: 'Aadhya Nair, 27',
        width: 164,
        online: true,
        favourite: _favourite,
        actions: [
          _action(
            ProfileCardActionKind.interest,
            label: 'Interested',
            onPressed: _noop,
          ),
          _action(ProfileCardActionKind.chat, onPressed: _noop),
        ],
      ),
      'details only': (w) => const ProfileCard(
        name: 'Aadhya',
        title: 'Aadhya Nair, 27',
        width: 160,
        onOpen: _noop,
        details: [
          ProfileCardDetail('Liked you back', emphasis: true),
          ProfileCardDetail('Kochi · 12 Jan 2026 and some extra long text'),
        ],
      ),
      'long name': (w) => ProfileCard(
        name: 'Alexandrina',
        title: _longName,
        width: 164,
        online: true,
        verified: true,
        favourite: _favourite,
        actions: _three(),
      ),
    };

    for (final width in [320.0, 360.0, 390.0, 430.0]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        for (final entry in variants.entries) {
          testWidgets('${entry.key} at $width x $scale does not overflow and '
              'matches ProfileCardMetrics.height', (tester) async {
            final card = entry.value(width);
            await _pump(tester, card, width: width, scale: scale);
            expect(tester.takeException(), isNull);
            final size = tester.getSize(find.byType(ProfileCard));
            final measured = ProfileCardMetrics.height(
              tester.element(find.byType(ProfileCard)),
              width: card.width!,
              actionCount: card.actions.length,
              interest: card.actions.any(
                (a) => a.kind == ProfileCardActionKind.interest,
              ),
              details: card.details,
            );
            expect(size.width, card.width);
            expect(size.height, closeTo(measured, .01));

            Future<void> check(String key) async {
              final finder = find.byKey(ValueKey(key));
              if (finder.evaluate().isEmpty) return;
              final s = tester.getSize(finder);
              // Three buttons on one line in a 2-column cell of a 320dp
              // phone share the row: full 48 px height, narrower width.
              final narrowRow =
                  card.actions.length == 3 &&
                  ProfileCardMetrics.buttonsPerRow(card.width!) < 3;
              expect(
                s.width,
                greaterThanOrEqualTo(narrowRow ? 36 : 48),
                reason: key,
              );
              expect(s.height, greaterThanOrEqualTo(48), reason: key);
            }

            for (final key in [
              'fav',
              'act-video',
              'act-audio',
              'act-chat',
              'act-interest',
            ]) {
              await check(key);
            }
          });
        }
      }
    }

    testWidgets('three buttons stay on one line in a narrow cell', (
      tester,
    ) async {
      await _pump(
        tester,
        ProfileCard(name: 'A', title: 'A, 20', width: 130, actions: _three()),
      );
      expect(tester.takeException(), isNull);
      final videoTop = tester.getTopLeft(
        find.byKey(const ValueKey('act-video')),
      );
      final chatTop = tester.getTopLeft(find.byKey(const ValueKey('act-chat')));
      expect(chatTop.dy, closeTo(videoTop.dy, 1));
    });

    testWidgets('reserveActionRow keeps the height of a card with actions', (
      tester,
    ) async {
      await _pump(
        tester,
        ProfileCard(name: 'A', title: 'A, 20', width: 164, actions: _three()),
      );
      final withActions = tester.getSize(find.byType(ProfileCard)).height;
      await _pump(
        tester,
        const ProfileCard(
          name: 'A',
          title: 'A, 20',
          width: 164,
          reserveActionRow: true,
        ),
      );
      expect(
        tester.getSize(find.byType(ProfileCard)).height,
        closeTo(withActions, .01),
      );
    });
  });

  group('grid', () {
    test('columnsFor picks 2, 3 or 4 columns', () {
      expect(ProfileCardGrid.columnsFor(360), 2);
      expect(ProfileCardGrid.columnsFor(560), 3);
      expect(ProfileCardGrid.columnsFor(900), 4);
    });

    testWidgets('rows share the tallest card height and never overflow', (
      tester,
    ) async {
      await _pump(
        tester,
        SizedBox(
          width: 360,
          child: ProfileCardGrid(
            columns: 2,
            count: 3,
            builder: (context, i) => ProfileCard(
              name: 'N$i',
              title: 'N$i, 2$i',
              onOpen: _noop,
              details: [if (i == 0) const ProfileCardDetail('Kochi')],
            ),
          ),
        ),
        width: 360,
        scale: 2,
      );
      expect(tester.takeException(), isNull);
      final cards = find.byType(ProfileCard);
      expect(cards, findsNWidgets(3));
      expect(
        tester.getSize(cards.at(0)).height,
        tester.getSize(cards.at(1)).height,
      );
    });

    testWidgets('the grid skeleton fills the same rows and is announced', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        const SizedBox(
          width: 360,
          child: ProfileCardGridSkeleton(
            columns: 2,
            itemBuilder: _skeletonCard,
          ),
        ),
        width: 360,
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(ProfileCard), findsNWidgets(4));
      expect(find.bySemanticsLabel('Loading…'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('the sliver grid builds rows lazily', (tester) async {
      await _pump(
        tester,
        SizedBox(
          width: 360,
          height: 1000,
          child: CustomScrollView(
            slivers: [
              SliverProfileCardGrid(
                columns: 2,
                count: 5,
                builder: (context, i) =>
                    ProfileCard(name: 'N$i', title: 'N$i, 2$i', onOpen: _noop),
              ),
            ],
          ),
        ),
        width: 360,
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(ProfileCard), findsNWidgets(5));
    });
  });

  group('every Video, Audio and Chat combination stays on one line', () {
    const kinds = [
      ProfileCardActionKind.video,
      ProfileCardActionKind.audio,
      ProfileCardActionKind.chat,
    ];
    // All eight combinations, from none to all three.
    final combos = [
      for (var mask = 0; mask < 8; mask++)
        [
          for (var i = 0; i < kinds.length; i++)
            if (mask & (1 << i) != 0) kinds[i],
        ],
    ];

    // 120: tiny; 134: a 2-column grid cell on a 320dp phone; 154: on 360dp;
    // 164: Home strip tile; 200: wide.
    for (final width in [120.0, 134.0, 154.0, 164.0, 200.0]) {
      testWidgets('card ${width.toInt()} wide', (tester) async {
        double? rowHeight;
        for (final shown in combos) {
          await _pump(
            tester,
            ProfileCard(
              name: 'Julia',
              title: 'Julia, 18',
              width: width,
              actions: [
                for (final kind in shown) _action(kind, onPressed: _noop),
              ],
            ),
            width: 320,
          );
          final names = shown.map((k) => k.name).join('+');
          expect(tester.takeException(), isNull, reason: names);
          final card = tester.getRect(find.byType(ProfileCard));
          for (final kind in kinds) {
            expect(
              find.byKey(ValueKey('act-${kind.name}')),
              shown.contains(kind) ? findsOneWidget : findsNothing,
              reason: '$names: ${kind.name}',
            );
          }
          if (shown.isEmpty) continue;
          final buttons = [
            for (final kind in shown)
              tester.getRect(find.byKey(ValueKey('act-${kind.name}'))),
          ];
          for (final button in buttons) {
            // One line: every button shares the first one's vertical centre,
            // keeps a full-height tap target and stays inside the card.
            expect(
              button.center.dy,
              closeTo(buttons.first.center.dy, 1),
              reason: names,
            );
            expect(
              button.height,
              greaterThanOrEqualTo(ProfileCardMetrics.tap - 1),
              reason: names,
            );
            expect(button.left, greaterThanOrEqualTo(card.left), reason: names);
            expect(button.right, lessThanOrEqualTo(card.right), reason: names);
          }
          // Every non-empty combination gives the card the same height.
          rowHeight ??= card.height;
          expect(card.height, closeTo(rowHeight, 0.5), reason: names);
        }
      });
    }
  });

  group('contact actions fill the row', () {
    Future<void> check(
      WidgetTester tester,
      List<ProfileCardActionKind> kinds,
      double cardWidth,
    ) async {
      await _pump(
        tester,
        ProfileCard(
          name: 'Julia',
          title: 'Julia, 18',
          width: cardWidth,
          actions: [for (final kind in kinds) _action(kind, onPressed: _noop)],
        ),
        width: 320,
      );
      expect(tester.takeException(), isNull);
      final card = tester.getRect(find.byType(ProfileCard));
      final buttons = [
        for (final kind in kinds)
          tester.getRect(find.byKey(ValueKey('act-${kind.name}'))),
      ];
      final left = buttons.map((r) => r.left).reduce((a, b) => a < b ? a : b);
      final right = buttons.map((r) => r.right).reduce((a, b) => a > b ? a : b);
      final inner = card.deflate(
        ProfileCardMetrics.inset + ProfileCardMetrics.actionSide,
      );
      // The buttons span the whole row (a tap target may extend a little past
      // the drawn pill) and never leave the card.
      expect(left, greaterThanOrEqualTo(card.left));
      expect(right, lessThanOrEqualTo(card.right));
      // Three round buttons keep their evenly spread look.
      if (kinds.length == 3) return;
      expect(left, lessThanOrEqualTo(inner.left + 1));
      expect(right, greaterThanOrEqualTo(inner.right - 1));
      final widths = buttons.map((r) => r.width).toList();
      for (final w in widths) {
        expect(w, closeTo(widths.first, 1));
      }
      for (var i = 1; i < buttons.length; i++) {
        expect(buttons[i].left - buttons[i - 1].right, lessThan(10));
      }
    }

    for (final width in [150.0, 164.0, 300.0]) {
      testWidgets('one action, card ${width.toInt()} wide', (tester) async {
        await check(tester, [ProfileCardActionKind.chat], width);
        await check(tester, [ProfileCardActionKind.audio], width);
        await check(tester, [ProfileCardActionKind.video], width);
      });

      testWidgets('two actions, card ${width.toInt()} wide', (tester) async {
        await check(tester, [
          ProfileCardActionKind.video,
          ProfileCardActionKind.chat,
        ], width);
        await check(tester, [
          ProfileCardActionKind.audio,
          ProfileCardActionKind.chat,
        ], width);
        await check(tester, [
          ProfileCardActionKind.video,
          ProfileCardActionKind.audio,
        ], width);
      });

      testWidgets('three actions, card ${width.toInt()} wide', (tester) async {
        await check(tester, [
          ProfileCardActionKind.video,
          ProfileCardActionKind.audio,
          ProfileCardActionKind.chat,
        ], width);
      });
    }

    testWidgets('one action shows its label, two on a tiny card show icons', (
      tester,
    ) async {
      await _pump(
        tester,
        ProfileCard(
          name: 'Julia',
          title: 'Julia, 18',
          width: 164,
          actions: [_action(ProfileCardActionKind.chat, onPressed: _noop)],
        ),
        width: 320,
      );
      expect(find.text('Chat'), findsOneWidget);
      await _pump(
        tester,
        ProfileCard(
          name: 'Julia',
          title: 'Julia, 18',
          width: 120,
          actions: [
            _action(ProfileCardActionKind.video, onPressed: _noop),
            _action(ProfileCardActionKind.audio, onPressed: _noop),
          ],
        ),
        width: 320,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Video'), findsNothing);
      expect(find.byIcon(Icons.videocam_rounded), findsOneWidget);
    });
  });
}
