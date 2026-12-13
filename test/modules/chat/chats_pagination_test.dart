// Infinite scroll on the conversations list: auto-load near the bottom, one
// request in flight, skeleton footer, inline retry, end of list, union merge
// for live updates, and a reset on search.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/chat/chats/presentation/bloc/chats_bloc.dart';
import 'package:luvzy_app/modules/chat/chats/presentation/bloc/chats_event.dart';
import 'package:luvzy_app/modules/chat/chats/presentation/bloc/chats_state.dart';
import 'package:luvzy_app/modules/chat/chats/presentation/pages/chats_page.dart';
import 'package:luvzy_app/modules/chat/domain/entities/chat_activity.dart';
import 'package:luvzy_app/modules/chat/domain/usecases/report_chat_activity.dart';
import 'package:luvzy_app/shared/widgets/skeletons.dart';

import '../../fakes/chat/chat_kit.dart';
import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/pump_app.dart';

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

Map<String, Object?> _row(int id, {int unread = 0}) => chatConversationJson(
  id: id,
  name: 'Chat $id',
  unread: unread,
  latest: chatMessageJson(id, 'Hello $id'),
);

/// Serves [ids] in pages of [perPage]; [answer] may delay or fail a page.
FakeHandler _pages(
  List<int> ids, {
  int perPage = 20,
  Future<FakeResponse?> Function(int page)? answer,
  int unreadEvery = 0,
}) => (request) async {
  final page = int.parse(request.uri.queryParameters['page'] ?? '1');
  final custom = await answer?.call(page);
  if (custom != null) return custom;
  final last = (ids.length / perPage).ceil().clamp(1, 1 << 30);
  final from = (page - 1) * perPage;
  final slice = ids.skip(from).take(perPage).toList();
  return FakeResponse.json(
    200,
    chatConversationsJson(
      [
        for (final id in slice)
          _row(id, unread: unreadEvery > 0 && id % unreadEvery == 0 ? 1 : 0),
      ],
      page: page,
      last: last,
      total: ids.length,
    ),
  );
};

Future<(ModuleTestKit, ChatKit)> _pump(
  WidgetTester tester,
  FakeHandler handler, {
  bool tall = false,
}) async {
  _ignoreTestFontOverflow();
  if (tall) useTallScreen(tester);
  final kit = ModuleTestKit();
  final chat = ChatKit(kit);
  kit.adapter.on('GET', '/chat/conversations', handler);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await chat.dispose();
    await kit.dispose();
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
  return (kit, chat);
}

ChatsState _state(WidgetTester tester) =>
    tester.element(find.byType(ChatsPage)).read<ChatsBloc>().state;

List<int> _loadedIds(WidgetTester tester) => [
  for (final c in (_state(tester) as ChatsLoaded).items) c.id,
];

List<int> _pagesAsked(ModuleTestKit kit) => [
  for (final r in kit.adapter.sent('GET', '/chat/conversations'))
    int.parse(r.uri.queryParameters['page'] ?? '1'),
];

Future<void> _scrollToEnd(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
    for (var j = 0; j < 4; j++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }
}

void main() {
  testWidgets('loads the next page near the bottom, one request at a time, '
      'with a skeleton footer, until the end', (tester) async {
    final gate = Completer<void>();
    final (kit, _) = await _pump(
      tester,
      _pages(
        [for (var i = 1; i <= 50; i++) i],
        answer: (page) async {
          if (page == 2) await gate.future;
          return null;
        },
      ),
    );
    // Page 1 alone does not reach the bottom zone: nothing else asked yet.
    expect(_pagesAsked(kit), [1]);
    expect(find.text('Load more'), findsNothing);

    // Rapid drags while page 2 is held back: one request only.
    await _scrollToEnd(tester);
    expect(_pagesAsked(kit), [1, 2]);
    expect((_state(tester) as ChatsLoaded).loadingMore, isTrue);
    expect(find.byType(SkeletonListTile), findsNWidgets(2));

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(SkeletonListTile), findsNothing);
    expect(_loadedIds(tester), [for (var i = 1; i <= 40; i++) i]);

    await _scrollToEnd(tester);
    await tester.pumpAndSettle();
    expect(_pagesAsked(kit), [1, 2, 3]);
    final ids = _loadedIds(tester);
    expect(ids, [for (var i = 1; i <= 50; i++) i]);
    expect(ids.toSet(), hasLength(ids.length));

    // At the end nothing more is asked.
    await _scrollToEnd(tester);
    await tester.pumpAndSettle();
    expect(_pagesAsked(kit), [1, 2, 3]);
    expect(find.text(_en.discoveryListTryAgain), findsNothing);
  });

  testWidgets('a short first page keeps loading until the list is filled or '
      'ends, without duplicate rows', (tester) async {
    final (kit, _) = await _pump(
      tester,
      _pages([for (var i = 1; i <= 12; i++) i], perPage: 3),
      tall: true,
    );
    expect(_pagesAsked(kit), [1, 2, 3, 4]);
    expect(_loadedIds(tester), [for (var i = 1; i <= 12; i++) i]);
    expect(find.text('Chat 12'), findsOneWidget);
  });

  testWidgets('a failed page shows Try again, pauses loading and appends '
      'after the retry', (tester) async {
    var failPage2 = true;
    final (kit, _) = await _pump(
      tester,
      _pages(
        [for (var i = 1; i <= 40; i++) i],
        answer: (page) async {
          if (page == 2 && failPage2) {
            return FakeResponse.json(503, {'message': 'Down.'});
          }
          return null;
        },
      ),
    );
    await _scrollToEnd(tester);
    await tester.pumpAndSettle();
    expect(find.text(_en.discoveryListTryAgain), findsOneWidget);
    expect(find.text('Down.'), findsOneWidget);
    expect(_pagesAsked(kit), [1, 2]);

    // Auto-load stays paused while the failure shows.
    await _scrollToEnd(tester);
    await tester.pumpAndSettle();
    expect(_pagesAsked(kit), [1, 2]);

    failPage2 = false;
    await tester.tap(find.text(_en.discoveryListTryAgain));
    await tester.pumpAndSettle();
    expect(_pagesAsked(kit), [1, 2, 2]);
    expect(find.text(_en.discoveryListTryAgain), findsNothing);
    expect(_loadedIds(tester), [for (var i = 1; i <= 40; i++) i]);
  });

  testWidgets('Unread only keeps loading pages until the end when no loaded '
      'row matches', (tester) async {
    final (kit, _) = await _pump(
      tester,
      _pages([for (var i = 1; i <= 60; i++) i]),
    );
    expect(_pagesAsked(kit), [1]);
    await tester.tap(find.text(_en.chatListFilterUnread));
    await pumpUntil(tester, () => _pagesAsked(kit).length >= 3);
    await tester.pumpAndSettle();
    expect(_pagesAsked(kit), [1, 2, 3]);
    expect(find.text(_en.chatListSearchEmptyTitle), findsOneWidget);
    expect(find.text(_en.chatListNoUnread), findsOneWidget);
  });

  testWidgets('search starts again at page one and drops a late answer for '
      'the old search', (tester) async {
    final gate = Completer<void>();
    final handler = _pages([for (var i = 1; i <= 40; i++) i]);
    final (kit, _) = await _pump(tester, (request) async {
      final search = request.uri.queryParameters['search'] ?? '';
      final page = request.uri.queryParameters['page'] ?? '1';
      if (search.isEmpty && page == '2') {
        await gate.future;
        return handler(request);
      }
      if (search == 'zed') {
        return FakeResponse.json(
          200,
          chatConversationsJson([_row(99)], total: 1),
        );
      }
      return handler(request);
    });
    await _scrollToEnd(tester);
    expect(_pagesAsked(kit), [1, 2]);

    tester
        .element(find.byType(ChatsPage))
        .read<ChatsBloc>()
        .add(const ChatsSearchChanged('zed'));
    await tester.pumpAndSettle();
    expect(_loadedIds(tester), [99]);

    // The late page 2 of the old search must not land in the new list.
    gate.complete();
    await tester.pumpAndSettle();
    expect(_loadedIds(tester), [99]);
    expect(find.text('Chat 99'), findsOneWidget);
  });

  testWidgets('a live update moves the active conversation to the top and '
      'keeps the pages loaded below it', (tester) async {
    var order = [for (var i = 1; i <= 40; i++) i];
    final (kit, _) = await _pump(tester, (request) {
      final page = int.parse(request.uri.queryParameters['page'] ?? '1');
      final slice = order.skip((page - 1) * 20).take(20);
      return FakeResponse.json(
        200,
        chatConversationsJson(
          [for (final id in slice) _row(id)],
          page: page,
          last: 2,
          total: 40,
        ),
      );
    });
    await _scrollToEnd(tester);
    await tester.pumpAndSettle();
    expect(_loadedIds(tester), [for (var i = 1; i <= 40; i++) i]);

    // Conversation 35 (page 2) gets a message and tops the server's order.
    order = [35, ...order.where((id) => id != 35)];
    kit.pushUpdate(['chat']);
    await letRealtimeArriveUntil(tester, () => _loadedIds(tester).first == 35);
    final ids = _loadedIds(tester);
    expect(ids.first, 35);
    expect(ids.toSet(), hasLength(40));
    expect(ids, hasLength(40));
  });

  testWidgets('reading a conversation below the first page clears its badge, '
      'the unread count and the Unread-only row without a request', (
    tester,
  ) async {
    final (kit, chat) = await _pump(
      tester,
      _pages([for (var i = 1; i <= 40; i++) i], unreadEvery: 30),
    );
    await _scrollToEnd(tester);
    await tester.pumpAndSettle();
    expect(_pagesAsked(kit), [1, 2]);
    ChatsLoaded loaded() => _state(tester) as ChatsLoaded;
    expect(loaded().items, hasLength(40));
    expect(loaded().unreadTotal, 1);

    // The thread read conversation 30, which sits on page 2.
    ReportChatActivity(chat.repository)(
      const ChatMessagesRead(1, conversationId: 30),
    );
    await tester.pumpAndSettle();
    expect(loaded().items.firstWhere((c) => c.id == 30).unreadCount, 0);
    expect(loaded().unreadTotal, 0);
    expect(loaded().items, hasLength(40));

    // Under Unread only the row is gone too.
    tester
        .element(find.byType(ChatsPage))
        .read<ChatsBloc>()
        .add(const ChatsFilterChanged(unreadOnly: true));
    await tester.pumpAndSettle();
    expect(loaded().visible, isEmpty);
    expect(_pagesAsked(kit), [1, 2]);
  });

  testWidgets('a head refresh that started before a read cannot bring the '
      'unread badge back', (tester) async {
    final gates = {2: Completer<void>(), 3: Completer<void>()};
    var calls = 0;
    final (kit, chat) = await _pump(tester, (request) async {
      final call = ++calls;
      // Calls 1 and 2 were answered before the read was committed.
      final unread = call <= 2 ? 1 : 0;
      await gates[call]?.future;
      return FakeResponse.json(
        200,
        chatConversationsJson([_row(1), _row(2, unread: unread)]),
      );
    });
    ChatsLoaded loaded() => _state(tester) as ChatsLoaded;
    expect(loaded().unreadTotal, 1);

    // A live update starts head request 2, which is held back.
    kit.pushUpdate(['chat']);
    await letRealtimeArriveUntil(tester, () => calls >= 2);
    expect(calls, 2);

    // The read lands meanwhile and starts a newer head request 3.
    ReportChatActivity(chat.repository)(
      const ChatMessagesRead(1, conversationId: 2),
    );
    await pumpUntil(tester, () => calls >= 3);
    expect(loaded().unreadTotal, 0);

    // The stale answer lands: the badge stays cleared.
    gates[2]!.complete();
    await tester.pumpAndSettle();
    expect(loaded().unreadTotal, 0);

    gates[3]!.complete();
    await tester.pumpAndSettle();
    expect(loaded().unreadTotal, 0);
    expect(calls, 3);
  });
}
