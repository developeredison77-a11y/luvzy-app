import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/chat/chats/presentation/bloc/chats_event.dart';
import 'package:luvzy_app/modules/chat/chats/presentation/pages/chats_page.dart';
import 'package:luvzy_app/shared/widgets/skeletons.dart';

import '../../fakes/chat/chat_kit.dart';
import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/pump_app.dart';

void main() {
  testWidgets('first load shows a skeleton; a refresh keeps the list', (
    tester,
  ) async {
    final original = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('overflowed')) return;
      original?.call(details);
    };
    addTearDown(() => FlutterError.onError = original);
    useTallScreen(tester);
    final kit = ModuleTestKit();
    final chat = ChatKit(kit);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await chat.dispose();
      await kit.dispose();
    });
    final gates = [Completer<void>(), Completer<void>()];
    var calls = 0;
    kit.adapter.on('GET', '/chat/conversations', (_) async {
      final call = calls++;
      await gates[call].future;
      return FakeResponse.json(
        200,
        chatConversationsJson([chatConversationJson()]),
      );
    });
    await pumpApp(
      tester,
      BlocProvider(
        create: (_) => chat.chatsBloc()..add(const ChatsStarted()),
        child: const ChatsPage(),
      ),
      mediaAuth: chat.mediaAuth,
    );
    await tester.pumpAndSettle();
    expect(find.byType(SkeletonListTile), findsWidgets);
    expect(find.text('Ananya'), findsNothing);

    gates[0].complete();
    await tester.pumpAndSettle();
    expect(find.byType(SkeletonListTile), findsNothing);
    expect(find.text('Ananya'), findsOneWidget);

    kit.pushUpdate(['chat']);
    await letRealtimeArrive(tester);
    expect(calls, 2);
    expect(find.byType(SkeletonListTile), findsNothing);
    expect(find.text('Ananya'), findsOneWidget);
    gates[1].complete();
    await tester.pumpAndSettle();
  });
}
