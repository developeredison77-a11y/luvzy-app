import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/modules/support/domain/entities/support_rules.dart';
import 'package:luvzy_app/modules/support/help/presentation/bloc/help_bloc.dart';
import 'package:luvzy_app/modules/support/help/presentation/bloc/help_event.dart';
import 'package:luvzy_app/modules/support/help/presentation/pages/help_page.dart';
import 'package:luvzy_app/modules/support/new_request/presentation/bloc/new_support_request_bloc.dart';
import 'package:luvzy_app/modules/support/new_request/presentation/pages/new_support_request_page.dart';
import 'package:luvzy_app/modules/support/requests/presentation/bloc/support_requests_bloc.dart';
import 'package:luvzy_app/modules/support/requests/presentation/bloc/support_requests_event.dart';
import 'package:luvzy_app/modules/support/requests/presentation/pages/support_requests_page.dart';
import 'package:luvzy_app/modules/support/thread/presentation/bloc/support_thread_bloc.dart';
import 'package:luvzy_app/modules/support/thread/presentation/bloc/support_thread_event.dart';
import 'package:luvzy_app/modules/support/thread/presentation/bloc/support_thread_state.dart';
import 'package:luvzy_app/modules/support/thread/presentation/pages/support_thread_page.dart';
import 'package:luvzy_app/shared/widgets/luvzy_tabs.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../fakes/support/support_kit.dart';
import '../../helpers/field_error_finders.dart';

void main() {
  late ModuleTestKit kit;
  late SupportKit support;

  setUp(() {
    kit = ModuleTestKit();
    support = SupportKit(kit);
  });

  tearDown(() => kit.dispose());

  /// Every support page as the module routes them, plus stubs.
  List<RouteBase> routes() => [
    GoRoute(
      path: AppRoutes.help,
      builder: (context, state) => BlocProvider<HelpBloc>(
        create: (_) => support.helpBloc()..add(const HelpStarted()),
        child: const HelpPage(),
      ),
    ),
    GoRoute(
      path: AppRoutes.supportRequests,
      builder: (context, state) => BlocProvider<SupportRequestsBloc>(
        create: (_) =>
            support.requestsBloc()..add(const SupportRequestsStarted()),
        child: const SupportRequestsPage(),
      ),
    ),
    GoRoute(
      path: AppRoutes.newSupportRequest,
      builder: (context, state) => BlocProvider<NewSupportRequestBloc>(
        create: (_) => support.newRequestBloc(),
        child: const NewSupportRequestPage(),
      ),
    ),
    GoRoute(
      path: AppRoutes.supportThread,
      builder: (context, state) => BlocProvider<SupportThreadBloc>(
        create: (_) => support.threadBloc()
          ..add(
            SupportThreadStarted(
              state.pathParameters[AppRoutes.referenceParam] ?? '',
            ),
          ),
        child: const SupportThreadPage(),
      ),
    ),
    stubRoute(AppRoutes.terms, 'terms page'),
    stubRoute(AppRoutes.privacy, 'privacy page'),
  ];

  Future<GoRouter> open(
    WidgetTester tester,
    String location, {
    Locale locale = const Locale('en'),
  }) {
    useTallScreen(tester);
    return pumpRouted(
      tester,
      routes: routes(),
      initial: location,
      mediaAuth: support.mediaAuth,
      locale: locale,
    );
  }

  group('help & FAQ', () {
    testWidgets('shows the server FAQ by topic without a token', (
      tester,
    ) async {
      kit.adapter.reply('GET', '/documents/faq', 200, faqJson());
      await open(tester, AppRoutes.help);
      final request = kit.adapter.sent('GET', '/documents/faq').single;
      expect(request.headers.containsKey('authorization'), isFalse);
      expect(find.text('Account & login'), findsNWidgets(2));
      expect(find.text('Who can use LUVZY?'), findsOneWidget);
      expect(find.text('How do I report someone?'), findsOneWidget);
      // An item without a question is skipped.
      expect(find.byType(ExpansionTile), findsNWidgets(2));
    });

    testWidgets('search and topics filter the questions', (tester) async {
      kit.adapter.reply('GET', '/documents/faq', 200, faqJson());
      await open(tester, AppRoutes.help);
      await tester.enterText(find.byType(TextField), 'REPORT');
      await tester.pumpAndSettle();
      expect(find.text('How do I report someone?'), findsOneWidget);
      expect(find.text('Who can use LUVZY?'), findsNothing);
      await tester.tap(find.widgetWithText(LuvzyTabPill, 'Account & login'));
      await tester.pumpAndSettle();
      expect(find.text('No matching questions'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '');
      await tester.pumpAndSettle();
      expect(find.text('Who can use LUVZY?'), findsOneWidget);
      expect(find.text('How do I report someone?'), findsNothing);
    });

    testWidgets('an answer links to the Terms of Service', (tester) async {
      kit.adapter.reply('GET', '/documents/faq', 200, faqJson());
      await open(tester, AppRoutes.help);
      await tester.tap(find.text('Who can use LUVZY?'));
      await tester.pumpAndSettle();
      expect(find.text('Adults aged 18 or older.'), findsOneWidget);
      // The unknown link value is ignored.
      expect(find.text('Read the Privacy Policy'), findsNothing);
      await tester.tap(find.text('View the Terms of Service'));
      await tester.pumpAndSettle();
      expect(find.text('terms page'), findsOneWidget);
    });

    testWidgets('help points to the real safety actions', (tester) async {
      kit.adapter.reply('GET', '/documents/faq', 200, faqJson());
      await open(tester, AppRoutes.help);
      await tester.ensureVisible(find.text('Safety and your account'));
      await tester.pumpAndSettle();
      expect(find.text('Safety and your account'), findsOneWidget);
      expect(find.textContaining('not connected yet'), findsNothing);
      expect(find.textContaining('123456'), findsNothing);
    });

    testWidgets('a failed FAQ shows Retry', (tester) async {
      var calls = 0;
      kit.adapter.on('GET', '/documents/faq', (_) {
        calls++;
        return calls == 1
            ? FakeResponse.json(503, {})
            : FakeResponse.json(200, faqJson());
      });
      await open(tester, AppRoutes.help);
      expect(find.text('Help & FAQ unavailable'), findsOneWidget);
      expect(
        find.text('This feature is temporarily unavailable.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Who can use LUVZY?'), findsOneWidget);
    });

    testWidgets('the contact card opens Contact us', (tester) async {
      kit.adapter
        ..reply('GET', '/documents/faq', 200, faqJson())
        ..reply('GET', '/support/requests', 200, {'data': []});
      await open(tester, AppRoutes.help);
      await tester.ensureVisible(find.text('Contact us'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Contact us'));
      await tester.pumpAndSettle();
      expect(find.text('No requests yet'), findsOneWidget);
    });

    testWidgets('renders in English for a non-English locale', (tester) async {
      kit.adapter.reply('GET', '/documents/faq', 200, faqJson());
      await open(tester, AppRoutes.help, locale: const Locale('ml'));
      expect(tester.takeException(), isNull);
      // FAQ text is server content, shown as received.
      expect(find.text('Who can use LUVZY?'), findsOneWidget);
    });
  });

  group('contact requests', () {
    testWidgets('lists requests with status and filters', (tester) async {
      kit.adapter.reply('GET', '/support/requests', 200, {
        'data': [
          requestJson('SR-7K3Q9M2A', 'Coins missing', replied: true, unread: 2),
          requestJson('SR-22222222', 'Old question', status: 'resolved'),
        ],
      });
      await open(tester, AppRoutes.supportRequests);
      expect(find.text('Coins missing'), findsOneWidget);
      expect(find.text('In progress'), findsOneWidget);
      expect(find.text('Resolved'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('All (2)'), findsOneWidget);
      await tester.tap(find.text('Resolved (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Coins missing'), findsNothing);
      expect(find.text('Old question'), findsOneWidget);
    });

    testWidgets('works for a member waiting for verification', (tester) async {
      // Gated APIs answer 403 verification_pending; support stays open, and
      // the support pages call nothing else.
      kit.adapter
        ..reply('GET', '/home', 403, {
          'message': 'Your profile is waiting for verification.',
          'code': 'verification_pending',
        })
        ..reply('GET', '/support/requests', 200, {
          'data': [requestJson(testReference, 'Verify me please')],
        });
      await open(tester, AppRoutes.supportRequests);
      expect(find.text('Verify me please'), findsOneWidget);
      expect(kit.adapter.requests.map((r) => '${r.method} ${r.path}'), [
        'GET /support/requests',
      ]);
    });

    testWidgets('a failed list shows Retry; empty shows the empty state', (
      tester,
    ) async {
      var calls = 0;
      kit.adapter.on('GET', '/support/requests', (_) {
        calls++;
        return calls == 1
            ? FakeResponse.json(500, {'message': 'Boom.'})
            : FakeResponse.json(200, {'data': []});
      });
      await open(tester, AppRoutes.supportRequests);
      expect(find.text('Requests unavailable'), findsOneWidget);
      expect(find.text('Boom.'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('No requests yet'), findsOneWidget);
    });

    testWidgets('a realtime support update refreshes the list', (tester) async {
      var calls = 0;
      kit.adapter.on('GET', '/support/requests', (_) {
        calls++;
        return FakeResponse.json(200, {
          'data': [
            requestJson(testReference, 'Coins missing', replied: calls > 1),
          ],
        });
      });
      await open(tester, AppRoutes.supportRequests);
      expect(find.text('Open'), findsOneWidget);
      kit.pushUpdate(['support']);
      await letRealtimeArrive(tester);
      expect(find.text('In progress'), findsOneWidget);
    });

    testWidgets('opening a request shows its chat', (tester) async {
      kit.adapter
        ..reply('GET', '/support/requests', 200, {
          'data': [requestJson(testReference, 'Coins missing')],
        })
        ..reply('GET', '/support/requests/$testReference', 200, threadJson());
      await open(tester, AppRoutes.supportRequests);
      await tester.tap(find.text('Coins missing'));
      await tester.pumpAndSettle();
      expect(find.text('My coins did not arrive.'), findsOneWidget);
      expect(find.text('LUVZY Support'), findsOneWidget);
      // Back on the list, it reloads.
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(kit.adapter.sent('GET', '/support/requests'), hasLength(2));
    });
  });

  group('new request', () {
    Future<void> fill(
      WidgetTester tester,
      String subject,
      String message,
    ) async {
      await tester.enterText(
        find.widgetWithText(TextField, 'Subject'),
        subject,
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Message'),
        message,
      );
    }

    testWidgets('checks the fields before sending', (tester) async {
      await open(tester, AppRoutes.newSupportRequest);
      await tester.tap(find.text('Send request'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a subject.'), findsOneWidget);
      expect(find.text('Enter your message.'), findsOneWidget);
      // Editing a field takes its message away at once.
      await fill(tester, 'Hi', 'Too short');
      await tester.pumpAndSettle();
      expect(find.text('Enter a subject.'), findsNothing);
      expect(find.text('Enter your message.'), findsNothing);
      // Sending again checks both fields again.
      await tester.tap(find.text('Send request'));
      await tester.pumpAndSettle();
      expect(
        find.text('Use at least 3 characters for the subject.'),
        findsOneWidget,
      );
      expect(
        find.text('Use at least 10 characters for the message.'),
        findsOneWidget,
      );
      expect(kit.adapter.sent('POST', '/support/requests'), isEmpty);
    });

    testWidgets('editing a field clears only its own message', (tester) async {
      await open(tester, AppRoutes.newSupportRequest);
      final subject = find.widgetWithText(TextField, 'Subject');
      final message = find.widgetWithText(TextField, 'Message');
      await tester.tap(find.text('Send request'));
      await tester.pumpAndSettle();
      expect(fieldErrorText(tester, subject), 'Enter a subject.');
      expect(fieldErrorText(tester, message), 'Enter your message.');

      await tester.enterText(subject, 'C');
      await tester.pump();
      expect(fieldErrorText(tester, subject), isNull);
      expect(fieldErrorText(tester, message), 'Enter your message.');

      await tester.enterText(message, 'M');
      await tester.pump();
      expect(fieldErrorText(tester, message), isNull);
    });

    testWidgets('editing a field clears the server message for it only', (
      tester,
    ) async {
      kit.adapter.reply('POST', '/support/requests', 422, {
        'message': 'Invalid.',
        'errors': {
          'subject': ['Subject is not allowed.'],
          'message': ['Message is not allowed.'],
        },
      });
      await open(tester, AppRoutes.newSupportRequest);
      await fill(tester, 'Coins missing', 'My coins did not arrive.');
      await tester.tap(find.text('Send request'));
      await tester.pumpAndSettle();
      final subject = find.widgetWithText(TextField, 'Subject');
      final message = find.widgetWithText(TextField, 'Message');
      expect(fieldErrorText(tester, subject), 'Subject is not allowed.');
      expect(fieldErrorText(tester, message), 'Message is not allowed.');

      await tester.enterText(subject, 'Coins missing now');
      await tester.pump();
      expect(fieldErrorText(tester, subject), isNull);
      expect(fieldErrorText(tester, message), 'Message is not allowed.');

      await tester.enterText(message, 'My coins did not arrive yet.');
      await tester.pump();
      expect(fieldErrorText(tester, message), isNull);
    });

    testWidgets('sends topic, subject and message, then opens the chat', (
      tester,
    ) async {
      kit.adapter
        ..reply('POST', '/support/requests', 201, threadJson())
        ..reply('GET', '/support/requests/$testReference', 200, threadJson());
      await open(tester, AppRoutes.newSupportRequest);
      await tester.tap(find.text('Coins'));
      await fill(tester, '  Coins   missing ', '  My coins did not arrive.  ');
      await tester.tap(find.text('Send request'));
      await tester.pumpAndSettle();
      expect(kit.adapter.sent('POST', '/support/requests').single.json, {
        'topic': 'coins',
        'subject': 'Coins missing',
        'message': 'My coins did not arrive.',
      });
      expect(
        find.text('Thanks! Your request was sent. Our team will reply here.'),
        findsOneWidget,
      );
      expect(find.text('We are checking.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('shows the server field messages (422)', (tester) async {
      kit.adapter.reply('POST', '/support/requests', 422, {
        'message': 'You already have 3 open requests.',
        'errors': {
          'subject': ['You already have 3 open requests.'],
        },
      });
      await open(tester, AppRoutes.newSupportRequest);
      await fill(tester, 'Coins missing', 'My coins did not arrive.');
      await tester.tap(find.text('Send request'));
      await tester.pumpAndSettle();
      expect(find.text('You already have 3 open requests.'), findsOneWidget);
    });

    testWidgets(
      'a 422 on the topic shows under the topics until one is picked',
      (tester) async {
        kit.adapter.reply('POST', '/support/requests', 422, {
          'message': 'Invalid.',
          'errors': {
            'topic': ['Choose a topic for your request.'],
          },
        });
        await open(tester, AppRoutes.newSupportRequest);
        await fill(tester, 'Coins missing', 'My coins did not arrive.');
        await tester.tap(find.text('Send request'));
        await tester.pumpAndSettle();
        // One match: under the topics, not also as a toast.
        expect(find.text('Choose a topic for your request.'), findsOneWidget);

        await tester.tap(find.text('Coins'));
        await tester.pump();
        expect(find.text('Choose a topic for your request.'), findsNothing);
        await settleToasts(tester);
      },
    );

    testWidgets('a rate limit (429) says to wait and keeps the text', (
      tester,
    ) async {
      kit.adapter.reply('POST', '/support/requests', 429, {
        'message': 'Too Many Attempts.',
      });
      await open(tester, AppRoutes.newSupportRequest);
      await fill(tester, 'Coins missing', 'My coins did not arrive.');
      await tester.tap(find.text('Send request'));
      await tester.pumpAndSettle();
      expect(
        find.text('Too many attempts. Please wait a moment and try again.'),
        findsOneWidget,
      );
      expect(find.text('Coins missing'), findsOneWidget);
      await settleToasts(tester);
    });

    group('unsaved input', () {
      Future<void> openPushed(WidgetTester tester) async {
        useTallScreen(tester);
        final router = await pumpRouted(
          tester,
          routes: [stubRoute('/start', 'start page'), ...routes()],
          initial: '/start',
          mediaAuth: support.mediaAuth,
        );
        // ignore: discarded_futures
        router.push<void>(AppRoutes.newSupportRequest);
        await tester.pumpAndSettle();
      }

      testWidgets('system back with no input leaves without asking', (
        tester,
      ) async {
        await openPushed(tester);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('start page'), findsOneWidget);
        expect(find.text('Discard changes?'), findsNothing);
      });

      testWidgets('whitespace only counts as no input', (tester) async {
        await openPushed(tester);
        await fill(tester, '   ', '  ');
        await tester.pump();
        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        expect(find.text('start page'), findsOneWidget);
      });

      testWidgets('system back asks; Cancel keeps the input', (tester) async {
        await openPushed(tester);
        await fill(tester, 'Coins missing', 'My coins did not arrive.');
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Discard changes?'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(find.text('Discard changes?'), findsNothing);
        expect(find.text('Coins missing'), findsOneWidget);
        expect(find.text('start page'), findsNothing);
      });

      testWidgets('system back asks; Discard leaves', (tester) async {
        await openPushed(tester);
        await fill(tester, 'Coins missing', '');
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Discard'));
        await tester.pumpAndSettle();
        expect(find.text('start page'), findsOneWidget);
        expect(find.byType(NewSupportRequestPage), findsNothing);
      });

      testWidgets('the Back button asks too', (tester) async {
        await openPushed(tester);
        await fill(tester, '', 'My coins did not arrive.');
        await tester.pump();
        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        expect(find.text('Discard changes?'), findsOneWidget);
        await tester.tap(find.text('Discard'));
        await tester.pumpAndSettle();
        expect(find.text('start page'), findsOneWidget);
      });

      testWidgets('sending still goes to the new request without asking', (
        tester,
      ) async {
        kit.adapter
          ..reply('POST', '/support/requests', 201, threadJson())
          ..reply('GET', '/support/requests/$testReference', 200, threadJson());
        await openPushed(tester);
        await fill(tester, 'Coins missing', 'My coins did not arrive.');
        await tester.tap(find.text('Send request'));
        await tester.pumpAndSettle();
        expect(find.text('Discard changes?'), findsNothing);
        expect(find.byType(NewSupportRequestPage), findsNothing);
        await settleToasts(tester);
      });
    });
  });

  group('request chat', () {
    String chat(String reference) => AppRoutes.supportThreadFor(reference);

    testWidgets('a malformed reference is never sent', (tester) async {
      await open(tester, chat('12'));
      expect(find.text('This request was not found.'), findsOneWidget);
      expect(kit.adapter.requests, isEmpty);
    });

    testWidgets('an unknown request (404) is not found', (tester) async {
      kit.adapter.reply('GET', '/support/requests/$testReference', 404, {});
      await open(tester, chat(testReference));
      expect(find.text('This request was not found.'), findsOneWidget);
    });

    testWidgets('marks the team replies read and sends a reply', (
      tester,
    ) async {
      kit.adapter
        ..reply(
          'GET',
          '/support/requests/$testReference',
          200,
          threadJson(status: 'resolved', unread: 1),
        )
        ..reply('PATCH', '/support/requests/$testReference/read', 200, {
          'read_count': 1,
        })
        ..reply('POST', '/support/requests/$testReference/messages', 201, {
          'data': messageJson(3, 'Thanks, still missing.'),
        });
      await open(tester, chat(testReference));
      expect(
        kit.adapter.sent('PATCH', '/support/requests/$testReference/read'),
        hasLength(1),
      );
      expect(find.text('Resolved'), findsOneWidget);
      await tester.enterText(
        find.byType(TextField),
        '  Thanks, still missing.  ',
      );
      await tester.tap(find.byTooltip('Send reply'));
      await tester.pumpAndSettle();
      expect(
        kit.adapter
            .sent('POST', '/support/requests/$testReference/messages')
            .single
            .json,
        {'body': 'Thanks, still missing.'},
      );
      expect(find.text('Thanks, still missing.'), findsOneWidget);
      // Writing on a resolved request reopens it; the field is cleared.
      expect(find.text('Open'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        isEmpty,
      );
      expect(find.text('Message sent to support.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('a refused reply keeps the text and says why', (tester) async {
      kit.adapter
        ..reply('GET', '/support/requests/$testReference', 200, threadJson())
        ..reply('POST', '/support/requests/$testReference/messages', 422, {
          'message': 'Please wait for our reply.',
          'errors': {
            'body': ['Please wait for our reply.'],
          },
        });
      await open(tester, chat(testReference));
      await tester.enterText(find.byType(TextField), 'Hello again');
      await tester.tap(find.byTooltip('Send reply'));
      await tester.pumpAndSettle();
      // One match: under the field, not also as a toast.
      expect(find.text('Please wait for our reply.'), findsOneWidget);
      expect(
        fieldErrorText(tester, find.byType(TextField)),
        'Please wait for our reply.',
      );
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        'Hello again',
      );

      await tester.enterText(find.byType(TextField), 'Hello again!');
      await tester.pump();
      expect(find.text('Please wait for our reply.'), findsNothing);
      expect(fieldErrorText(tester, find.byType(TextField)), isNull);
      await settleToasts(tester);
    });

    testWidgets('an empty reply is not sent', (tester) async {
      kit.adapter.reply(
        'GET',
        '/support/requests/$testReference',
        200,
        threadJson(),
      );
      await open(tester, chat(testReference));
      await tester.tap(find.byTooltip('Send reply'));
      await tester.pumpAndSettle();
      expect(find.text('Type a message first.'), findsOneWidget);
      expect(
        kit.adapter.sent('POST', '/support/requests/$testReference/messages'),
        isEmpty,
      );
      await settleToasts(tester);
    });

    testWidgets('a realtime support update brings the team reply', (
      tester,
    ) async {
      var calls = 0;
      kit.adapter.on('GET', '/support/requests/$testReference', (_) {
        calls++;
        return FakeResponse.json(
          200,
          threadJson(
            messages: [
              messageJson(1, 'My coins did not arrive.'),
              if (calls > 1) messageJson(2, 'Fixed now.', mine: false),
            ],
          ),
        );
      });
      await open(tester, chat(testReference));
      expect(find.text('Fixed now.'), findsNothing);
      kit.pushUpdate(['support']);
      await letRealtimeArrive(tester);
      expect(find.text('Fixed now.'), findsOneWidget);
    });
  });

  group('SupportThreadBloc', () {
    test('polls while live updates are down, not while they are up', () async {
      kit.adapter.reply(
        'GET',
        '/support/requests/$testReference',
        200,
        threadJson(),
      );
      final bloc = support.threadBloc(
        pollInterval: const Duration(milliseconds: 10),
      );
      addTearDown(bloc.close);
      bloc.add(const SupportThreadStarted(testReference));
      await bloc.stream.firstWhere((s) => s is SupportThreadLoaded);
      int polled() =>
          kit.adapter.sent('GET', '/support/requests/$testReference').length;
      // Wait for the polls themselves, not a fixed time: a loaded machine
      // fires a 10 ms timer late.
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while (polled() <= 2 && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(polled(), greaterThan(2));
      kit.socket.running = true;
      // Let a poll already on its way finish before counting.
      var before = kit.adapter.requests.length;
      var quiet = 0;
      final quietDeadline = DateTime.now().add(const Duration(seconds: 5));
      while (quiet < 3 && DateTime.now().isBefore(quietDeadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        final now = kit.adapter.requests.length;
        quiet = now == before ? quiet + 1 : 0;
        before = now;
      }
      expect(quiet, 3, reason: 'polling kept going while live updates ran');
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(kit.adapter.requests.length, before);
    });

    test('replies are marked read only while the page is active', () async {
      kit.adapter
        ..reply(
          'GET',
          '/support/requests/$testReference',
          200,
          threadJson(unread: 2),
        )
        ..reply('PATCH', '/support/requests/$testReference/read', 200, {
          'read_count': 2,
        });
      final bloc = support.threadBloc(pollInterval: const Duration(hours: 1));
      addTearDown(bloc.close);
      bloc
        ..add(const SupportThreadActivityChanged(false))
        ..add(const SupportThreadStarted(testReference));
      final loaded =
          await bloc.stream.firstWhere((s) => s is SupportThreadLoaded)
              as SupportThreadLoaded;
      expect(loaded.thread.unreadCount, 2);
      expect(
        kit.adapter.sent('PATCH', '/support/requests/$testReference/read'),
        isEmpty,
      );
      bloc.add(const SupportThreadActivityChanged(true));
      final read = await bloc.stream.firstWhere(
        (s) => s is SupportThreadLoaded && s.thread.unreadCount == 0,
      );
      expect(read, isA<SupportThreadLoaded>());
      for (var i = 0; i < 50; i++) {
        if (kit.adapter.requests.any((r) => r.method == 'PATCH')) break;
        await Future<void>.delayed(const Duration(milliseconds: 2));
      }
      expect(
        kit.adapter.sent('PATCH', '/support/requests/$testReference/read'),
        hasLength(1),
      );
    });
  });

  group('SupportRules', () {
    test('mirror the server rules', () {
      expect(SupportRules.isReference('SR-7K3Q9M2A'), isTrue);
      expect(SupportRules.isReference('SR-7K3Q9M2I'), isFalse);
      expect(SupportRules.isReference('sr-7k3q9m2a'), isFalse);
      expect(SupportRules.cleanSubject('  a \n  b  '), 'a b');
      final ok = SupportRules.validate('Hey', '0123456789');
      expect(ok.isValid, isTrue);
      final long = SupportRules.validate('x' * 121, 'y' * 2001);
      expect(long.subject, SupportFieldIssue.tooLong);
      expect(long.message, SupportFieldIssue.tooLong);
      // An emoji counts as one character, as on the server.
      expect(SupportRules.validate('😀😀😀', '😀' * 10).isValid, isTrue);
    });
  });
}
