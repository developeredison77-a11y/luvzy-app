// WhatsApp-style ticks on the member's own chat bubbles.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/chat/domain/entities/chat_message.dart';
import 'package:luvzy_app/modules/chat/thread/presentation/widgets/message_bubble.dart';
import 'package:luvzy_app/shared/style/palette.dart';

import '../../helpers/pump_app.dart';

final _en = appText;

Future<void> _pump(
  WidgetTester tester, {
  required bool mine,
  required MessageStatus status,
}) => pumpApp(
  tester,
  MessageBubble(
    message: ChatMessage(
      id: 1,
      senderId: 7,
      body: 'Hello',
      mine: mine,
      createdAt: DateTime(2026, 12, 9, 10, 30),
    ),
    status: status,
  ),
);

Icon _tick(WidgetTester tester, MessageStatus status) =>
    tester.widget<Icon>(find.byKey(ValueKey('chat-tick-${status.name}')));

void main() {
  testWidgets('a removed message shows a note instead of its text', (
    tester,
  ) async {
    await pumpApp(
      tester,
      MessageBubble(
        message: ChatMessage(
          id: 1,
          senderId: 7,
          body: 'Hello',
          mine: false,
          removed: true,
          createdAt: DateTime(2026, 12, 9, 10, 30),
        ),
        status: MessageStatus.sent,
      ),
    );
    expect(find.text(_en.chatMessageRemoved), findsOneWidget);
    expect(find.text('Hello'), findsNothing);
  });

  testWidgets('a sent message shows one grey tick', (tester) async {
    await _pump(tester, mine: true, status: MessageStatus.sent);
    final tick = _tick(tester, MessageStatus.sent);
    expect(tick.icon, Icons.done_rounded);
    expect(tick.color, isNot(Palette.tickRead));
    expect(find.bySemanticsLabel(_en.chatTickSent), findsOneWidget);
  });

  testWidgets('a delivered message shows two grey ticks', (tester) async {
    await _pump(tester, mine: true, status: MessageStatus.delivered);
    final tick = _tick(tester, MessageStatus.delivered);
    expect(tick.icon, Icons.done_all_rounded);
    expect(tick.color, isNot(Palette.tickRead));
    expect(find.bySemanticsLabel(_en.chatTickDelivered), findsOneWidget);
  });

  testWidgets('a read message shows two blue ticks', (tester) async {
    await _pump(tester, mine: true, status: MessageStatus.read);
    final tick = _tick(tester, MessageStatus.read);
    expect(tick.icon, Icons.done_all_rounded);
    expect(tick.color, Palette.tickRead);
    expect(find.bySemanticsLabel(_en.chatTickRead), findsOneWidget);
  });

  testWidgets('messages from the other member have no ticks', (tester) async {
    await _pump(tester, mine: false, status: MessageStatus.read);
    expect(find.byIcon(Icons.done_rounded), findsNothing);
    expect(find.byIcon(Icons.done_all_rounded), findsNothing);
    expect(find.text('Hello'), findsOneWidget);
  });
}
