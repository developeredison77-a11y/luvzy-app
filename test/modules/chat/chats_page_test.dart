// Conversations list page tests. Ports of the screens group of the old
// test/chat_test.dart:
//  - 'conversation list renders server data, search and unread'
//  - 'conversation list shows the empty state'
//  - 'conversation list shows the error state'
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/chat/chats/presentation/bloc/chats_bloc.dart';
import 'package:luvzy_app/modules/chat/chats/presentation/bloc/chats_event.dart';
import 'package:luvzy_app/modules/chat/chats/presentation/pages/chats_page.dart';

import '../../fakes/chat/chat_kit.dart';
import '../../fakes/support/module_test_kit.dart';

final _en = appText;

/// The test font is much wider than the real UI font, so dense rows can
/// report overflows that do not happen on a device.
void _ignoreTestFontOverflow() {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);
}

/// The conversations page over a fake server; [setup] sets its answers.
Future<ModuleTestKit> _pump(
  WidgetTester tester,
  void Function(ModuleTestKit kit) setup,
) async {
  _ignoreTestFontOverflow();
  useTallScreen(tester);
  final kit = ModuleTestKit();
  final chat = ChatKit(kit);
  setup(kit);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await chat.dispose();
    await kit.dispose();
  });
  await pumpRouted(
    tester,
    mediaAuth: chat.mediaAuth,
    initial: AppRoutes.chats,
    routes: [
      GoRoute(
        path: AppRoutes.chats,
        builder: (context, state) => BlocProvider(
          create: (_) => chat.chatsBloc()..add(const ChatsStarted()),
          child: const Scaffold(body: ChatsPage()),
        ),
      ),
      stubRoute(AppRoutes.thread, 'page-thread'),
    ],
  );
  return kit;
}

void main() {
  testWidgets('conversation list renders server data, search and unread', (
    tester,
  ) async {
    final kit = await _pump(
      tester,
      (kit) => kit.adapter.reply(
        'GET',
        '/chat/conversations',
        200,
        chatConversationsJson([
          chatConversationJson(
            unread: 2,
            latest: chatMessageJson(3, 'See you soon'),
          ),
          chatConversationJson(
            id: 6,
            name: 'Meera',
            latest: chatMessageJson(4, 'Thanks', mine: true),
          ),
        ], total: 2),
      ),
    );
    expect(find.text('Ananya'), findsOneWidget);
    expect(find.text('See you soon'), findsOneWidget);
    // Own messages are marked in the preview.
    expect(find.text('Meera'), findsOneWidget);
    expect(find.text(_en.chatListLatestMine('Thanks')), findsOneWidget);
    // The unread badge and the unread chip carry the server's count.
    expect(find.text('2'), findsOneWidget);
    expect(find.text(_en.chatListFilterUnreadCount(2)), findsOneWidget);
    // One page only: no Load more button and no further request.
    expect(find.text('Load more'), findsNothing);
    expect(kit.adapter.sent('GET', '/chat/conversations'), hasLength(1));
    expect(
      kit.adapter.sent('GET', '/chat/conversations').single.uri.queryParameters,
      {'page': '1', 'per_page': '20'},
    );

    // The unread chip keeps only conversations with unread messages.
    await tester.tap(find.text(_en.chatListFilterUnreadCount(2)));
    await tester.pumpAndSettle();
    expect(find.text('Ananya'), findsOneWidget);
    expect(find.text('Meera'), findsNothing);
    await tester.tap(find.text(_en.chatListFilterAll));
    await tester.pumpAndSettle();
    expect(find.text('Meera'), findsOneWidget);

    // Search asks the server after the typing pause.
    await tester.enterText(find.byType(TextField), 'ana');
    await tester.pump(const Duration(milliseconds: 450));
    await pumpUntil(
      tester,
      () => kit.adapter
          .sent('GET', '/chat/conversations')
          .any((r) => r.uri.queryParameters['search'] == 'ana'),
    );
    await tester.pumpAndSettle();

    // Opening a conversation goes to its thread.
    await tester.tap(find.text('Ananya'));
    await tester.pumpAndSettle();
    expect(find.text('page-thread'), findsOneWidget);
  });

  testWidgets('a conversation moved to the top keeps its row element', (
    tester,
  ) async {
    final kit = await _pump(
      tester,
      (kit) => kit.adapter.reply(
        'GET',
        '/chat/conversations',
        200,
        chatConversationsJson([
          chatConversationJson(latest: chatMessageJson(3, 'See you soon')),
          chatConversationJson(
            id: 6,
            name: 'Meera',
            latest: chatMessageJson(4, 'Thanks'),
          ),
        ], total: 2),
      ),
    );
    Element meera() => tester.element(find.byKey(const ValueKey<Object>(6)));
    final before = meera();
    expect(
      tester.getTopLeft(find.byKey(const ValueKey<Object>(6))).dy,
      greaterThan(tester.getTopLeft(find.byKey(const ValueKey<Object>(5))).dy),
    );

    // A realtime change puts Meera first.
    kit.adapter.reply(
      'GET',
      '/chat/conversations',
      200,
      chatConversationsJson([
        chatConversationJson(
          id: 6,
          name: 'Meera',
          latest: chatMessageJson(5, 'Newer'),
        ),
        chatConversationJson(latest: chatMessageJson(3, 'See you soon')),
      ], total: 2),
    );
    tester
        .element(find.byType(ChatsPage))
        .read<ChatsBloc>()
        .add(const ChatsChangesArrived());
    await pumpUntil(tester, () => find.text('Newer').evaluate().isNotEmpty);
    await tester.pumpAndSettle();

    expect(
      tester.getTopLeft(find.byKey(const ValueKey<Object>(6))).dy,
      lessThan(tester.getTopLeft(find.byKey(const ValueKey<Object>(5))).dy),
    );
    expect(identical(meera(), before), isTrue);
  });

  testWidgets('conversation list shows the empty state', (tester) async {
    await _pump(
      tester,
      (kit) => kit.adapter.reply(
        'GET',
        '/chat/conversations',
        200,
        chatConversationsJson([]),
      ),
    );
    expect(find.text(_en.chatListEmptyTitle), findsOneWidget);
    expect(find.text(_en.chatListEmptyMessage), findsOneWidget);
  });

  testWidgets('conversation list shows the error state', (tester) async {
    final kit = await _pump(
      tester,
      (kit) => kit.adapter.reply('GET', '/chat/conversations', 503, {
        'message': 'Down.',
      }),
    );
    expect(find.text(_en.chatListUnavailableTitle), findsOneWidget);
    expect(find.text('Down.'), findsOneWidget);

    // Retry asks again and shows what the server now answers.
    kit.adapter.reply(
      'GET',
      '/chat/conversations',
      200,
      chatConversationsJson([chatConversationJson()]),
    );
    await tester.tap(find.text(_en.commonActionRetry));
    await tester.pumpAndSettle();
    expect(find.text(_en.chatListUnavailableTitle), findsNothing);
    expect(find.text('Ananya'), findsOneWidget);
  });
}
