// Ports of the ChatThreadController group of the old test/chat_test.dart:
//  - 'polls every 4 seconds only while active and appends new messages'
//  - 'keeps polling on the interval until paused'
//  - 'surfaces the contact-details rejection and keeps the draft' (bloc
//    half: the failure and the key; the page half is in thread_page_test)
//  - 'a failed send keeps its key for the retry; a new draft gets a new one'
//    (the new-draft half the old map marked PARTIAL)
// Time is the widget tester's fake clock: a poll tick is `tester.pump(4s)`.
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/chat/thread/presentation/bloc/thread_bloc.dart';
import 'package:luvzy_app/modules/chat/thread/presentation/bloc/thread_event.dart';
import 'package:luvzy_app/modules/chat/thread/presentation/bloc/thread_state.dart';

import '../../fakes/chat/chat_kit.dart';
import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/support/module_test_kit.dart';

const _contactRule =
    'For your safety, sharing phone numbers, email addresses, links, or '
    'social media handles in chat is not allowed. Keep your conversation '
    'here.';

void main() {
  late ModuleTestKit kit;
  late ChatKit chat;
  late ThreadBloc bloc;
  var polls = 0;

  setUp(() {
    polls = 0;
    kit = ModuleTestKit();
    chat = ChatKit(kit);
    kit.adapter
      ..reply('GET', '/chat/conversations/5', 200, {
        'data': chatConversationJson(readThrough: 2),
      })
      ..on('GET', '/chat/conversations/5/messages', (request) {
        if (request.uri.queryParameters.containsKey('after_id')) {
          polls++;
          return FakeResponse.json(
            200,
            polls == 1
                ? chatMessagesJson([chatMessageJson(4, 'New one')], after: 4)
                : chatMessagesJson([], after: 4),
          );
        }
        return FakeResponse.json(
          200,
          chatMessagesJson([
            chatMessageJson(2, 'Mine', mine: true),
            chatMessageJson(3, 'Theirs'),
          ]),
        );
      })
      ..reply('PATCH', '/chat/conversations/5/read', 200, {'read_count': 1});
  });

  Future<void> open(WidgetTester tester) async {
    bloc = chat.threadBloc();
    addTearDown(() async {
      await bloc.close();
      await chat.dispose();
      await kit.dispose();
    });
    bloc.add(const ThreadStarted(conversationId: 5));
    await pumpUntil(tester, () => bloc.state is ThreadReady);
  }

  ThreadReady ready() => bloc.state as ThreadReady;
  List<int> ids() => ready().messages.map((m) => m.id).toList();
  Iterable<RecordedRequest> posts() =>
      kit.adapter.sent('POST', '/chat/conversations/5/messages');
  bool failed() => bloc.state is ThreadReady && ready().failure != null;

  testWidgets('polls every 4 seconds only while active and appends new '
      'messages', (tester) async {
    await open(tester);
    expect(bloc.pollInterval, const Duration(seconds: 4));
    expect(chatPollInterval, const Duration(seconds: 4));

    // Not in front yet: time passes and nothing is asked.
    await tester.pump(const Duration(seconds: 20));
    expect(polls, 0);

    // Coming to the front catches up at once, before any interval.
    bloc.add(const ThreadForegroundChanged(foreground: true));
    await pumpUntil(tester, () => polls == 1 && ids().length == 3);
    expect(ids(), [2, 3, 4]);
    expect(
      kit.adapter
          .sent('GET', '/chat/conversations/5/messages')
          .last
          .uri
          .queryParameters['after_id'],
      '3',
    );

    // One more poll per interval, and a poll with nothing new adds nothing.
    await tester.pump(const Duration(seconds: 3));
    expect(polls, 1);
    await tester.pump(const Duration(seconds: 1));
    await pumpUntil(tester, () => polls == 2);
    expect(ids(), [2, 3, 4]);

    // Paused: no request however long it lasts.
    bloc.add(const ThreadForegroundChanged(foreground: false));
    await tester.pump();
    final before = kit.adapter.requests.length;
    await tester.pump(const Duration(minutes: 2));
    expect(kit.adapter.requests.length, before);
    expect(polls, 2);
  });

  testWidgets('keeps polling on the interval until paused', (tester) async {
    await open(tester);
    bloc.add(const ThreadForegroundChanged(foreground: true));
    await pumpUntil(tester, () => polls == 1);
    for (var tick = 2; tick <= 4; tick++) {
      await tester.pump(chatPollInterval);
      await pumpUntil(tester, () => polls == tick);
    }
    expect(polls, 4);

    bloc.add(const ThreadForegroundChanged(foreground: false));
    await tester.pump();
    await tester.pump(chatPollInterval * 5);
    expect(polls, 4);

    // Back in front: one catch-up poll, then the interval resumes.
    bloc.add(const ThreadForegroundChanged(foreground: true));
    await pumpUntil(tester, () => polls == 5);
    await tester.pump(chatPollInterval);
    await pumpUntil(tester, () => polls == 6);

    // Leave the thread so no poll timer outlives the test.
    bloc.add(const ThreadForegroundChanged(foreground: false));
    await tester.pump();
  });

  testWidgets('surfaces the contact-details rejection and keeps the draft', (
    tester,
  ) async {
    kit.adapter.reply('POST', '/chat/conversations/5/messages', 422, {
      'message': _contactRule,
      'errors': {
        'body': [_contactRule],
      },
    });
    await open(tester);
    bloc.add(const ThreadSendRequested('call 9876543210'));
    await pumpUntil(tester, failed);
    expect(ready().failure!.fieldError('body'), _contactRule);
    expect(ready().busy, ThreadBusy.idle);
    // Nothing was added to the thread.
    expect(ids(), [2, 3]);

    // Editing the draft clears the error; the page keeps the text itself.
    bloc.add(const ThreadDraftChanged());
    await pumpUntil(tester, () => ready().failure == null);

    // The server refused this text: sending it again is a new request with
    // a new key, not a replay of the refused one.
    bloc.add(const ThreadSendRequested('call 9876543210'));
    await pumpUntil(tester, () => posts().length == 2);
    final keys = posts().map((r) => r.json['idempotency_key']).toList();
    expect(keys, ['key-1', 'key-2']);
  });

  testWidgets('a failed send keeps its key for the retry; a new draft gets a '
      'new one', (tester) async {
    var attempts = 0;
    kit.adapter.on('POST', '/chat/conversations/5/messages', (request) {
      attempts++;
      return attempts == 1
          ? FakeResponse.json(500, {'message': 'Try again.'})
          : FakeResponse.json(201, {
              'data': chatMessageJson(10, 'Hello', mine: true),
            });
    });
    await open(tester);
    bloc.add(const ThreadSendRequested('Hello'));
    await pumpUntil(tester, failed);
    bloc.add(const ThreadSendRequested('Hello'));
    await pumpUntil(tester, () => ids().contains(10));
    bloc.add(const ThreadSendRequested('Another'));
    await pumpUntil(tester, () => posts().length == 3);
    final keys = posts().map((r) => r.json['idempotency_key']).toList();
    expect(keys, ['key-1', 'key-1', 'key-2']);
  });

  testWidgets('socket live: only a slow safety poll, hints still refresh at '
      'once', (tester) async {
    kit.socket.running = true;
    await open(tester);
    expect(chatSafetyPollInterval, const Duration(seconds: 30));
    bloc.add(const ThreadForegroundChanged(foreground: true));
    await pumpUntil(tester, () => polls == 1);

    // Seven 4 s ticks pass with the socket up: no request.
    await tester.pump(const Duration(seconds: 28));
    expect(polls, 1);
    // The eighth tick (32 s) is the safety poll.
    await tester.pump(const Duration(seconds: 4));
    await pumpUntil(tester, () => polls == 2);

    // A realtime hint refreshes at once, live or not.
    kit.pushUpdate(['chat']);
    // The hub's debounce timer runs on the real clock.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await pumpUntil(tester, () => polls == 3);

    bloc.add(const ThreadForegroundChanged(foreground: false));
    await tester.pump();
  });

  testWidgets('socket live then down: back to the fast poll at the next '
      'tick, and slow again when it returns', (tester) async {
    kit.socket.running = true;
    await open(tester);
    bloc.add(const ThreadForegroundChanged(foreground: true));
    await pumpUntil(tester, () => polls == 1);
    await tester.pump(const Duration(seconds: 12));
    expect(polls, 1);

    kit.socket.running = false;
    await tester.pump(chatPollInterval);
    await pumpUntil(tester, () => polls == 2);
    await tester.pump(chatPollInterval);
    await pumpUntil(tester, () => polls == 3);

    kit.socket.running = true;
    await tester.pump(const Duration(seconds: 24));
    expect(polls, 3);

    bloc.add(const ThreadForegroundChanged(foreground: false));
    await tester.pump();
  });
}
