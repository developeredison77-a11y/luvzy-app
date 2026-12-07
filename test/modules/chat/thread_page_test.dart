// Thread page tests. Ports of the screens group of the old test/chat_test.dart:
//  - 'thread shows messages, read receipts and the low-message warning'
//  - 'thread shows the purchase prompt, top-up CTA and send errors'
//  - 'thread shows an error state with retry'
//  - 'polling pauses while the app is in the background'
//  - 'sending shows the server rejection under the field'
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/chat/thread/presentation/bloc/thread_event.dart';
import 'package:luvzy_app/modules/chat/thread/presentation/pages/thread_page.dart';
import 'package:luvzy_app/modules/chat/thread/presentation/widgets/thread_composer.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../../fakes/chat/chat_kit.dart';
import '../../fakes/support/module_test_kit.dart';

final _en = appText;

const _contactRule =
    'For your safety, sharing phone numbers, email addresses, links, or '
    'social media handles in chat is not allowed. Keep your conversation '
    'here.';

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

class _Page {
  _Page(this.kit, this.router);

  final ModuleTestKit kit;
  final GoRouter router;

  int get polls => kit.adapter
      .sent('GET', '/chat/conversations/5/messages')
      .where((r) => r.uri.queryParameters.containsKey('after_id'))
      .length;
}

/// The thread page for conversation 5 over a fake server. [setup] changes
/// the server's answers before the page opens.
Future<_Page> _pump(
  WidgetTester tester, {
  void Function(ModuleTestKit kit)? setup,
}) async {
  _ignoreTestFontOverflow();
  useTallScreen(tester);
  final kit = ModuleTestKit();
  final chat = ChatKit(kit);
  kit.adapter
    ..reply('GET', '/chat/conversations/5', 200, {
      'data': chatConversationJson(),
    })
    ..reply('GET', '/chat/conversations/5/messages', 200, chatMessagesJson([]))
    ..reply('PATCH', '/chat/conversations/5/read', 200, {'read_count': 1});
  setup?.call(kit);
  addTearDown(() async {
    AppToast.dismiss();
    // Leave the page: its bloc closes and the poll timer is cancelled.
    await tester.pumpWidget(const SizedBox());
    await chat.dispose();
    await kit.dispose();
  });
  final router = await pumpRouted(
    tester,
    mediaAuth: chat.mediaAuth,
    initial: AppRoutes.threadFor(5),
    routes: [
      GoRoute(
        path: AppRoutes.thread,
        builder: (context, state) => BlocProvider(
          create: (_) =>
              chat.threadBloc()..add(const ThreadStarted(conversationId: 5)),
          child: const ThreadPage(),
        ),
      ),
      stubRoute(AppRoutes.wallet, 'wallet screen'),
      stubRoute(AppRoutes.settings, 'settings screen'),
      stubRoute(AppRoutes.chats, 'page-chats'),
    ],
  );
  return _Page(kit, router);
}

void main() {
  testWidgets(
    'thread shows messages, read receipts and the low-message warning',
    (tester) async {
      final page = await _pump(
        tester,
        setup: (kit) => kit.adapter
          ..reply('GET', '/chat/conversations/5', 200, {
            'data': chatConversationJson(remaining: 2, readThrough: 2),
          })
          ..reply(
            'GET',
            '/chat/conversations/5/messages',
            200,
            chatMessagesJson([
              chatMessageJson(2, 'Mine', mine: true),
              chatMessageJson(3, 'Theirs'),
            ]),
          ),
      );
      expect(find.text('Theirs'), findsOneWidget);
      expect(find.text('Mine'), findsOneWidget);
      // The server says the other side read up to message 2.
      expect(find.textContaining('· ${_en.chatTickRead}'), findsOneWidget);
      expect(find.textContaining('· ${_en.chatTickSent}'), findsNothing);
      expect(find.text(_en.chatBannerLowTitle), findsOneWidget);
      expect(find.text(_en.chatBannerLowMessage(2, 'Ananya')), findsOneWidget);
      expect(find.text(_en.chatThreadMessagesLeft(2)), findsOneWidget);
      // The incoming message is reported read while the thread is in front.
      expect(
        page.kit.adapter
            .sent('PATCH', '/chat/conversations/5/read')
            .single
            .json,
        {'through_id': 3},
      );
    },
  );

  testWidgets('thread shows the purchase prompt, top-up CTA and send errors', (
    tester,
  ) async {
    final page = await _pump(
      tester,
      setup: (kit) => kit.adapter.reply('GET', '/chat/conversations/5', 200, {
        'data': chatConversationJson(
          remaining: 0,
          limitReached: true,
          extension: {
            'messages': 20,
            'coins': 500,
            'plan_name': 'Gold',
            'wallet_balance': 100,
          },
        ),
      }),
    );
    // Allowance used up and 100 coins cannot buy a 500-coin package.
    expect(find.text(_en.chatThreadLimitReached), findsWidgets);
    expect(
      find.text(_en.chatBannerShortMessage(100, 500, 20, 'Ananya')),
      findsOneWidget,
    );
    expect(find.text(_en.chatEmptySayHello), findsOneWidget);
    // The composer is closed: no buy button, no send request possible.
    expect(find.text(_en.chatBannerGetMessages(20)), findsNothing);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    expect(find.text(_en.chatBannerAddCoins), findsOneWidget);
    await tester.tap(find.text(_en.chatBannerAddCoins));
    await tester.pumpAndSettle();
    expect(find.text('wallet screen'), findsOneWidget);
    expect(
      page.kit.adapter.sent('POST', '/chat/conversations/5/extensions'),
      isEmpty,
    );
  });

  testWidgets('a refused package purchase asks for a top-up and shows the '
      'server reason', (tester) async {
    const reason = 'Not enough coins. You need 60 coins and have 10.';
    final page = await _pump(
      tester,
      setup: (kit) => kit.adapter
        ..reply('GET', '/chat/conversations/5', 200, {
          'data': chatConversationJson(
            remaining: 0,
            limitReached: true,
            extension: {
              'messages': 20,
              'coins': 60,
              'plan_name': 'Gold',
              'wallet_balance': 100,
            },
          ),
        })
        ..reply('POST', '/chat/conversations/5/extensions', 422, {
          'message': reason,
          'errors': {
            'coins': [reason],
          },
        }),
    );
    // The page believes the 100 coins are enough, so it offers the package.
    expect(find.text(_en.chatBannerContinue), findsOneWidget);
    await tester.tap(find.text(_en.chatBannerGetMessages(20)));
    await tester.pumpAndSettle();
    expect(find.text(_en.chatExtensionTitle), findsOneWidget);
    await tester.tap(find.text(_en.chatExtensionConfirm));
    await tester.pumpAndSettle();
    // The server is the authority: it refused, so the prompt becomes a
    // top-up and the refusal is shown under the field.
    expect(
      page.kit.adapter.sent('POST', '/chat/conversations/5/extensions'),
      hasLength(1),
    );
    expect(find.text(_en.chatBannerAddCoins), findsOneWidget);
    expect(find.text(_en.chatBannerGetMessages(20)), findsNothing);
    expect(find.text(reason), findsOneWidget);
  });

  testWidgets('chat off by them: read-only bar, no composer or banner', (
    tester,
  ) async {
    await _pump(
      tester,
      setup: (kit) => kit.adapter
        ..reply('GET', '/chat/conversations/5', 200, {
          'data': chatConversationJson(
            remaining: 0,
            limitReached: true,
            chatOff: 'by_them',
          ),
        })
        ..reply(
          'GET',
          '/chat/conversations/5/messages',
          200,
          chatMessagesJson([chatMessageJson(3, 'Old message')]),
        ),
    );
    expect(find.text('Old message'), findsOneWidget);
    expect(find.text(_en.chatOffByThem), findsOneWidget);
    expect(find.text(_en.chatOffOpenSettings), findsNothing);
    expect(find.byType(ThreadComposer), findsNothing);
    expect(find.text(_en.chatThreadSafetyNote), findsNothing);
    expect(find.text(_en.chatBannerContinue), findsNothing);
    expect(find.text(_en.chatThreadLimitReached), findsNothing);
    expect(find.text(_en.chatAllowancePackage(10, 20)), findsNothing);
  });

  testWidgets('chat off by me: bar opens Settings', (tester) async {
    await _pump(
      tester,
      setup: (kit) => kit.adapter.reply('GET', '/chat/conversations/5', 200, {
        'data': chatConversationJson(chatOff: 'by_me'),
      }),
    );
    expect(find.text(_en.chatOffByMe), findsOneWidget);
    expect(find.byType(ThreadComposer), findsNothing);
    await tester.tap(find.text(_en.chatOffOpenSettings));
    await tester.pumpAndSettle();
    expect(find.text('settings screen'), findsOneWidget);
  });

  testWidgets('thread shows an error state with retry', (tester) async {
    await _pump(
      tester,
      setup: (kit) => kit.adapter
        ..reply('GET', '/chat/conversations/5', 403, {
          'message': 'You cannot access this conversation.',
        })
        ..reply('GET', '/chat/conversations/5/messages', 403, {
          'message': 'You cannot access this conversation.',
        }),
    );
    expect(find.text(_en.chatThreadUnavailableTitle), findsOneWidget);
    expect(find.text('You cannot access this conversation.'), findsOneWidget);
    expect(find.text(_en.commonActionRetry), findsOneWidget);
  });

  testWidgets('retry reloads the thread once the server answers', (
    tester,
  ) async {
    final page = await _pump(
      tester,
      setup: (kit) => kit.adapter
        ..reply('GET', '/chat/conversations/5', 403, {
          'message': 'You cannot access this conversation.',
        })
        ..reply('GET', '/chat/conversations/5/messages', 403, {
          'message': 'You cannot access this conversation.',
        }),
    );
    page.kit.adapter
      ..reply('GET', '/chat/conversations/5', 200, {
        'data': chatConversationJson(),
      })
      ..reply(
        'GET',
        '/chat/conversations/5/messages',
        200,
        chatMessagesJson([chatMessageJson(3, 'Theirs')]),
      );
    await tester.tap(find.text(_en.commonActionRetry));
    await tester.pumpAndSettle();
    expect(find.text(_en.chatThreadUnavailableTitle), findsNothing);
    expect(find.text('Theirs'), findsOneWidget);
  });

  testWidgets('polling pauses while the app is in the background', (
    tester,
  ) async {
    final page = await _pump(tester);
    expect(page.polls, 0);
    // The poll interval is the app's 4 seconds.
    await tester.pump(const Duration(seconds: 3));
    expect(page.polls, 0);
    await tester.pump(const Duration(seconds: 2));
    await pumpUntil(tester, () => page.polls == 1);

    for (final next in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(next);
    }
    await tester.pump(const Duration(seconds: 20));
    expect(page.polls, 1);

    for (final next in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(next);
    }
    // Resuming catches up at once, without waiting for the interval.
    await pumpUntil(tester, () => page.polls == 2);
  });

  testWidgets('sending shows the server rejection under the field', (
    tester,
  ) async {
    final page = await _pump(
      tester,
      setup: (kit) => kit.adapter
        ..reply('GET', '/chat/conversations/5', 200, {
          'data': chatConversationJson(unlimited: true, remaining: null),
        })
        ..reply('POST', '/chat/conversations/5/messages', 422, {
          'message': _contactRule,
          'errors': {
            'body': [_contactRule],
          },
        }),
    );
    await tester.enterText(find.byType(TextField), 'whatsapp me');
    await tester.pump();
    await tester.tap(find.byTooltip(_en.chatThreadSend));
    await tester.pumpAndSettle();
    await pumpUntil(
      tester,
      () => page.kit.adapter
          .sent('POST', '/chat/conversations/5/messages')
          .isNotEmpty,
    );
    await tester.pumpAndSettle();
    expect(
      page.kit.adapter
          .sent('POST', '/chat/conversations/5/messages')
          .single
          .json,
      containsPair('body', 'whatsapp me'),
    );
    expect(find.text(_contactRule), findsOneWidget);
    // The safety note gives way to the rejection, and the draft is kept so
    // it can be edited.
    expect(find.text(_en.chatThreadSafetyNote), findsNothing);
    expect(find.text('whatsapp me'), findsOneWidget);

    // Editing the draft takes the rejection away.
    await tester.enterText(find.byType(TextField), 'hello there');
    await tester.pumpAndSettle();
    expect(find.text(_contactRule), findsNothing);
    expect(find.text(_en.chatThreadSafetyNote), findsOneWidget);
  });
}
