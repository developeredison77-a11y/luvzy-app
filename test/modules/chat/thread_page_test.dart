// Thread page tests. Ports of the screens group of the old test/chat_test.dart:
//  - 'thread shows messages, read receipts and the low-message warning'
//  - 'thread shows the purchase prompt, top-up CTA and send errors'
//  - 'thread shows an error state with retry'
//  - 'polling pauses while the app is in the background'
//  - 'sending shows the server rejection under the field'
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/shared/widgets/member_avatar.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/chat/thread/presentation/bloc/thread_event.dart';
import 'package:luvzy_app/modules/chat/thread/presentation/pages/thread_page.dart';
import 'package:luvzy_app/modules/chat/thread/presentation/widgets/thread_composer.dart';
import 'package:luvzy_app/shared/style/palette.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';
import 'package:luvzy_app/shared/widgets/pagination/pagination_footer.dart';
import 'package:luvzy_app/core/composition/session_hooks.dart';
import 'package:luvzy_app/injection_container.dart';
import 'package:luvzy_app/modules/chat/chat_module.dart';
import 'package:luvzy_app/modules/chat/domain/repositories/chat_repository.dart';
import '../../helpers/pump_app.dart';
import 'package:luvzy_app/modules/auth/domain/entities/account.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/refresh_session.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/restore_session.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/watch_session.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_bloc.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_state.dart';
import '../../fakes/auth/fake_auth_repository.dart';
import '../../fakes/core/fake_http_adapter.dart';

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

/// An [AuthGateBloc] that is already in [state] (it never starts).
class _GateStub extends AuthGateBloc {
  _GateStub(AuthGateState state, FakeAuthRepository repository)
    : super(
        restoreSession: RestoreSession(repository),
        refreshSession: RefreshSession(repository),
        watchSessionChanges: WatchSessionChanges(repository),
        watchAccountChanges: WatchAccountChanges(repository),
        hooks: SessionHooks(),
      ) {
    emit(state);
  }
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
  int accountId = 1,
  int conversationId = 5,
  Future<int> Function()? liveBalance,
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
  final gate = _GateStub(
    AuthGateActive(
      account: Account(id: accountId, name: 'Me', role: Account.roleBoy),
    ),
    FakeAuthRepository(),
  );
  addTearDown(() async {
    await gate.close();
    AppToast.dismiss();
    // Leave the page: its bloc closes and the poll timer is cancelled.
    await tester.pumpWidget(const SizedBox());
    await chat.dispose();
    await kit.dispose();
  });
  final router = await pumpRouted(
    tester,
    mediaAuth: chat.mediaAuth,
    initial: AppRoutes.threadFor(conversationId),
    routes: [
      GoRoute(
        path: AppRoutes.thread,
        builder: (context, state) => BlocProvider<AuthGateBloc>.value(
          value: gate,
          child: BlocProvider(
            create: (_) =>
                chat.threadBloc()
                  ..add(ThreadStarted(conversationId: conversationId)),
            child: ThreadPage(liveBalance: liveBalance),
          ),
        ),
      ),
      stubRoute(AppRoutes.wallet, 'wallet screen'),
      stubRoute(AppRoutes.settings, 'settings screen'),
      stubRoute(AppRoutes.chats, 'page-chats'),
      stubRoute(AppRoutes.memberProfileFull, 'member profile screen'),
    ],
  );
  return _Page(kit, router);
}

void main() {
  testWidgets('a deleted counterpart cannot be opened or written to', (
    tester,
  ) async {
    final conversation = chatConversationJson();
    (conversation['participant'] as Map<String, Object?>)['deleted'] = true;
    await _pump(
      tester,
      setup: (kit) => kit.adapter.reply('GET', '/chat/conversations/5', 200, {
        'data': conversation,
      }),
    );
    await tester.pump();
    expect(find.text(appText.chatDeletedMember), findsOneWidget);
    expect(find.text('Ananya'), findsNothing);
    expect(find.text(appText.chatThreadDeletedMemberNote), findsOneWidget);
    expect(
      tester.widget<ThreadComposer>(find.byType(ThreadComposer)).enabled,
      isFalse,
    );
  });

  testWidgets('the photo and name open the member profile on top', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byType(MemberAvatar),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('member profile screen'), findsOneWidget);
  });

  testWidgets('View profile in the menu opens the member profile on top', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View profile'));
    await tester.pumpAndSettle();
    expect(find.text('member profile screen'), findsOneWidget);
  });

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
      // Two blue ticks on the read message, and no single (sent) tick.
      expect(find.byKey(const ValueKey('chat-tick-read')), findsOneWidget);
      expect(find.byKey(const ValueKey('chat-tick-sent')), findsNothing);
      final tick = tester.widget<Icon>(
        find.byKey(const ValueKey('chat-tick-read')),
      );
      expect(tick.icon, Icons.done_all_rounded);
      expect(tick.color, Palette.tickRead);
      expect(find.bySemanticsLabel(_en.chatTickRead), findsOneWidget);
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

  testWidgets('a pack that the balance cannot complete asks for coins while '
      'earlier messages stay open', (tester) async {
    await _pump(
      tester,
      setup: (kit) => kit.adapter.reply('GET', '/chat/conversations/5', 200, {
        'data': chatConversationJson(
          remaining: 9,
          nextChargeCoins: 150,
          messagesUntilCharge: 9,
          canAffordNextCharge: false,
        ),
      }),
    );
    expect(find.text(_en.chatBannerRechargeTitle), findsOneWidget);
    expect(
      find.text(_en.chatBannerRechargeMessage(9, 150, 100, 'Ananya')),
      findsOneWidget,
    );
    expect(find.text(_en.chatThreadMessagesLeft(9)), findsOneWidget);
    // Only the completing message is blocked: the composer stays open.
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isTrue);
    expect(find.text(_en.chatBannerAddCoins), findsOneWidget);
    await tester.tap(find.text(_en.chatBannerAddCoins));
    await tester.pumpAndSettle();
    expect(find.text('wallet screen'), findsOneWidget);
  });

  testWidgets('when only the charging message is left and unaffordable the '
      'composer closes with a recharge prompt', (tester) async {
    await _pump(
      tester,
      setup: (kit) => kit.adapter.reply('GET', '/chat/conversations/5', 200, {
        'data': chatConversationJson(
          remaining: 0,
          limitReached: true,
          nextChargeCoins: 150,
          messagesUntilCharge: 0,
          canAffordNextCharge: false,
        ),
      }),
    );
    expect(
      find.text(_en.chatBannerRechargeNowMessage(150, 100, 'Ananya')),
      findsOneWidget,
    );
    expect(find.text(_en.chatBannerLimitTitle), findsNothing);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    expect(find.text(_en.chatBannerAddCoins), findsOneWidget);
  });

  testWidgets('a paused account sees the pause note, not an Add coins prompt', (
    tester,
  ) async {
    await _pump(
      tester,
      setup: (kit) => kit.adapter.reply('GET', '/chat/conversations/5', 200, {
        'data': chatConversationJson(
          remaining: 0,
          limitReached: true,
          nextChargeCoins: 150,
          messagesUntilCharge: 0,
          canAffordNextCharge: false,
          spendingPaused: true,
        ),
      }),
    );
    expect(find.text(_en.chatBannerPausedTitle), findsOneWidget);
    expect(find.text(_en.chatBannerPausedMessage), findsOneWidget);
    expect(find.text(_en.chatBannerAddCoins), findsNothing);
    expect(find.text(_en.chatBannerRechargeTitle), findsNothing);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
  });

  testWidgets('a blocked pack start shows the pause note and no composer', (
    tester,
  ) async {
    await _pump(
      tester,
      setup: (kit) => kit.adapter.reply('GET', '/chat/conversations/5', 200, {
        'data': chatConversationJson(
          remaining: 0,
          limitReached: true,
          packStartBlocked: true,
          extension: {
            'messages': 20,
            'coins': 10,
            'plan_name': 'Chat pack',
            'wallet_balance': 100,
          },
        ),
      }),
    );
    expect(find.text(_en.chatBannerPausedTitle), findsOneWidget);
    expect(find.text(_en.chatBannerPausedMessage), findsOneWidget);
    expect(find.text(_en.chatBannerAddCoins), findsNothing);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
  });

  testWidgets('the composer sits a little lower while the keyboard is open', (
    tester,
  ) async {
    await _pump(tester);
    double bottomPadding() {
      final padding = tester.widget<Padding>(
        find
            .ancestor(
              of: find.byType(ThreadComposer),
              matching: find.byType(Padding),
            )
            .first,
      );
      return (padding.padding as EdgeInsets).bottom;
    }

    expect(bottomPadding(), 12);
    tester.view.viewInsets = const FakeViewPadding(bottom: 600);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(bottomPadding(), 8);
  });

  testWidgets('an affordable pack shows no recharge prompt', (tester) async {
    await _pump(
      tester,
      setup: (kit) => kit.adapter.reply('GET', '/chat/conversations/5', 200, {
        'data': chatConversationJson(
          remaining: 40,
          nextChargeCoins: 10,
          messagesUntilCharge: 19,
          canAffordNextCharge: true,
        ),
      }),
    );
    expect(find.text(_en.chatBannerRechargeTitle), findsNothing);
    expect(find.text(_en.chatBannerLowTitle), findsNothing);
    expect(find.text(_en.chatThreadMessagesLeft(40)), findsOneWidget);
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

  for (final (name, liveBalance, after) in [
    ('the live balance', () async => 2060, '2,000'),
    ('the last known balance when that fails', () async => throw 'down', '40'),
  ]) {
    testWidgets('the buy confirmation counts from $name', (tester) async {
      await _pump(
        tester,
        liveBalance: liveBalance,
        setup: (kit) => kit.adapter.reply('GET', '/chat/conversations/5', 200, {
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
        }),
      );
      await tester.tap(find.text(_en.chatBannerGetMessages(20)));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(_en.chatExtensionBalanceAfter(after)),
        findsOneWidget,
      );
    });
  }

  testWidgets('a live balance below the pack price opens the wallet, not '
      'a confirmation', (tester) async {
    final page = await _pump(
      tester,
      liveBalance: () async => 40,
      setup: (kit) => kit.adapter.reply('GET', '/chat/conversations/5', 200, {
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
      }),
    );
    await tester.tap(find.text(_en.chatBannerGetMessages(20)));
    await tester.pumpAndSettle();
    expect(find.text(_en.chatExtensionTitle), findsNothing);
    expect(find.text('wallet screen'), findsOneWidget);
    expect(
      page.kit.adapter.sent('POST', '/chat/conversations/5/extensions'),
      isEmpty,
    );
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

  group('the unsent draft is kept for the session', () {
    setUp(ThreadDrafts.clear);
    tearDown(ThreadDrafts.clear);

    String fieldText(WidgetTester tester) =>
        tester.widget<TextField>(find.byType(TextField)).controller!.text;

    Future<void> leave(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    }

    void serveSix(ModuleTestKit kit) => kit.adapter
      ..reply('GET', '/chat/conversations/6', 200, {
        'data': chatConversationJson(id: 6),
      })
      ..reply(
        'GET',
        '/chat/conversations/6/messages',
        200,
        chatMessagesJson([]),
      )
      ..reply('PATCH', '/chat/conversations/6/read', 200, {'read_count': 1});

    test(
      'signing out drops every draft; a new session start keeps them',
      () async {
        final kit = ModuleTestKit();
        sl.registerSingleton<ChatRepository>(ChatKit(kit).repository);
        addTearDown(resetServiceLocator);
        ThreadDrafts.write('1:6', 'half a message');

        const module = ChatModule();
        await module.onSessionStarted(
          const SessionContext(userId: 1, role: 'boy', isActive: true),
        );
        expect(ThreadDrafts.read('1:6'), 'half a message');

        await module.onSessionEnded();
        expect(ThreadDrafts.read('1:6'), isNull);
      },
    );

    testWidgets('comes back for the same account and conversation', (
      tester,
    ) async {
      await _pump(tester);
      await tester.enterText(find.byType(TextField), 'half a thought');
      await tester.pump();
      await leave(tester);
      await _pump(tester);
      expect(fieldText(tester), 'half a thought');
    });

    testWidgets('a page still open at sign-out does not write it back', (
      tester,
    ) async {
      await _pump(tester);
      await tester.enterText(find.byType(TextField), 'typed before sign out');
      await tester.pump();
      // The session ends (its hooks run) before the router closes the page.
      ThreadDrafts.clear();
      await leave(tester);
      await _pump(tester);
      expect(fieldText(tester), isEmpty);
    });

    testWidgets('is not shown to another account', (tester) async {
      await _pump(tester);
      await tester.enterText(find.byType(TextField), 'private');
      await tester.pump();
      await leave(tester);
      await _pump(tester, accountId: 2);
      expect(fieldText(tester), isEmpty);
    });

    testWidgets('is not shown in another conversation', (tester) async {
      await _pump(tester);
      await tester.enterText(find.byType(TextField), 'for five only');
      await tester.pump();
      await leave(tester);
      await _pump(tester, conversationId: 6, setup: serveSix);
      expect(fieldText(tester), isEmpty);
    });

    testWidgets('is gone after the message is sent', (tester) async {
      await _pump(
        tester,
        setup: (kit) => kit.adapter.reply(
          'POST',
          '/chat/conversations/5/messages',
          201,
          {'data': chatMessageJson(11, 'sent text', mine: true)},
        ),
      );
      await tester.enterText(find.byType(TextField), 'sent text');
      await tester.pump();
      await tester.tap(find.byTooltip(_en.chatThreadSend));
      await tester.pumpAndSettle();
      expect(fieldText(tester), isEmpty);
      await leave(tester);
      await _pump(tester);
      expect(fieldText(tester), isEmpty);
    });

    testWidgets('is not kept when leaving while the send is in flight', (
      tester,
    ) async {
      final reply = Completer<FakeResponse>();
      await _pump(
        tester,
        setup: (kit) => kit.adapter.on(
          'POST',
          '/chat/conversations/5/messages',
          (r) => reply.future,
        ),
      );
      await tester.enterText(find.byType(TextField), 'in flight');
      await tester.pump();
      await tester.tap(find.byTooltip(_en.chatThreadSend));
      await tester.pump();
      await leave(tester);
      reply.complete(
        FakeResponse.json(201, {
          'data': chatMessageJson(11, 'in flight', mine: true),
        }),
      );
      await tester.pumpAndSettle();
      await _pump(tester);
      expect(fieldText(tester), isEmpty);
    });
  });

  group('older messages load by themselves', () {
    int olderCalls(_Page page) => page.kit.adapter
        .sent('GET', '/chat/conversations/5/messages')
        .where((r) => r.uri.queryParameters.containsKey('before_id'))
        .length;

    void serve(
      ModuleTestKit kit,
      FutureOr<FakeResponse> Function(RecordedRequest r) older,
    ) {
      kit.adapter.on('GET', '/chat/conversations/5/messages', (r) {
        if (r.uri.queryParameters.containsKey('before_id')) return older(r);
        return FakeResponse.json(
          200,
          chatMessagesJson(
            [chatMessageJson(8, 'Newest'), chatMessageJson(9, 'Latest')],
            hasMore: true,
            before: 8,
          ),
        );
      });
    }

    testWidgets('loads the older page near the top, with no button', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        setup: (kit) => serve(
          kit,
          (r) => FakeResponse.json(
            200,
            chatMessagesJson([
              chatMessageJson(6, 'Old six'),
              chatMessageJson(7, 'Old seven'),
              chatMessageJson(8, 'Newest'),
            ]),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(olderCalls(page), 1);
      expect(
        page.kit.adapter
            .sent('GET', '/chat/conversations/5/messages')
            .last
            .uri
            .queryParameters['before_id'],
        '8',
      );
      expect(find.text('Old six'), findsOneWidget);
      expect(find.text('Old seven'), findsOneWidget);
      // Deduped: the overlapping id 8 shows once.
      expect(find.text('Newest'), findsOneWidget);
      expect(find.text('Load earlier messages'), findsNothing);
      expect(find.byType(PaginationFooter), findsNothing);
    });

    testWidgets('shows a skeleton while loading, one request in flight', (
      tester,
    ) async {
      final gate = Completer<FakeResponse>();
      final page = await _pump(
        tester,
        setup: (kit) => serve(kit, (r) => gate.future),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(PaginationFooter), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, 300));
      await tester.pump(const Duration(milliseconds: 50));
      expect(olderCalls(page), 1);
      gate.complete(
        FakeResponse.json(200, chatMessagesJson([chatMessageJson(7, 'Old')])),
      );
      await tester.pumpAndSettle();
      expect(find.text('Old'), findsOneWidget);
      expect(olderCalls(page), 1);
    });

    testWidgets('a failure pauses loading and Try again resumes it', (
      tester,
    ) async {
      var fail = true;
      final page = await _pump(
        tester,
        setup: (kit) => serve(
          kit,
          (r) => fail
              ? const FakeResponse(500, '{"message":"boom"}')
              : FakeResponse.json(
                  200,
                  chatMessagesJson([chatMessageJson(7, 'Old seven')]),
                ),
        ),
      );
      await tester.pumpAndSettle();
      expect(olderCalls(page), 1);
      expect(find.text(_en.discoveryListTryAgain), findsOneWidget);
      // No toast and no new request while paused.
      await tester.drag(find.byType(ListView), const Offset(0, 300));
      await tester.pumpAndSettle();
      expect(olderCalls(page), 1);
      fail = false;
      await tester.tap(find.text(_en.discoveryListTryAgain));
      await tester.pumpAndSettle();
      expect(olderCalls(page), 2);
      expect(find.text('Old seven'), findsOneWidget);
      expect(find.text(_en.discoveryListTryAgain), findsNothing);
    });
  });
}
