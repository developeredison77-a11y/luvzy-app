// WhatsApp-style ticks on the last message of a conversation row.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/chat/chats/presentation/widgets/conversation_tile.dart';
import 'package:luvzy_app/modules/chat/data/models/chat_models.dart';
import 'package:luvzy_app/shared/style/palette.dart';

import '../../fakes/chat/chat_kit.dart';
import '../../helpers/pump_app.dart';

final _en = appText;

Future<void> _pump(
  WidgetTester tester, {
  required bool mine,
  int? readThrough,
  int? deliveredThrough,
}) {
  final json = chatConversationJson(
    readThrough: readThrough,
    latest: chatMessageJson(7, 'Hi', mine: mine),
  )..['delivered_through_id'] = deliveredThrough;
  return pumpApp(
    tester,
    ConversationTile(conversation: ChatModels.conversation(json), onTap: () {}),
  );
}

Icon? _tick(WidgetTester tester, String state) {
  final found = find.byKey(ValueKey('chat-tick-$state'));
  return found.evaluate().isEmpty ? null : tester.widget<Icon>(found);
}

void main() {
  testWidgets('a deleted member has no name, only Deleted member', (
    tester,
  ) async {
    final json = chatConversationJson();
    (json['participant'] as Map<String, Object?>)['deleted'] = true;
    await pumpApp(
      tester,
      ConversationTile(
        conversation: ChatModels.conversation(json),
        onTap: () {},
      ),
    );
    expect(find.text(_en.chatDeletedMember), findsOneWidget);
    expect(find.text('Ananya'), findsNothing);
  });

  testWidgets('my last message not yet delivered shows one tick', (
    tester,
  ) async {
    await _pump(tester, mine: true);
    expect(_tick(tester, 'sent')?.icon, Icons.done_rounded);
    expect(_tick(tester, 'delivered'), isNull);
    expect(find.bySemanticsLabel(_en.chatTickSent), findsOneWidget);
  });

  testWidgets('my delivered last message shows two grey ticks', (tester) async {
    await _pump(tester, mine: true, deliveredThrough: 7);
    final tick = _tick(tester, 'delivered')!;
    expect(tick.icon, Icons.done_all_rounded);
    expect(tick.color, isNot(Palette.tickRead));
  });

  testWidgets('my read last message shows two blue ticks', (tester) async {
    await _pump(tester, mine: true, readThrough: 7, deliveredThrough: 7);
    final tick = _tick(tester, 'read')!;
    expect(tick.icon, Icons.done_all_rounded);
    expect(tick.color, Palette.tickRead);
    expect(find.bySemanticsLabel(_en.chatTickRead), findsOneWidget);
  });

  testWidgets('their last message has no ticks', (tester) async {
    await _pump(tester, mine: false, readThrough: 7);
    expect(find.byIcon(Icons.done_rounded), findsNothing);
    expect(find.byIcon(Icons.done_all_rounded), findsNothing);
    expect(find.text('Hi'), findsOneWidget);
  });
}
