import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/notifications/inbox/presentation/bloc/inbox_bloc.dart';
import 'package:luvzy_app/modules/notifications/inbox/presentation/bloc/inbox_event.dart';
import 'package:luvzy_app/modules/notifications/inbox/presentation/pages/inbox_page.dart';
import 'package:luvzy_app/shared/widgets/skeletons.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/notifications/notifications_kit.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/pump_app.dart';

void main() {
  late ModuleTestKit kit;
  late NotificationsKit notifications;

  setUp(() {
    kit = ModuleTestKit();
    notifications = NotificationsKit(kit);
  });

  tearDown(() => kit.dispose());

  testWidgets('first load shows a skeleton; a refresh keeps the items', (
    tester,
  ) async {
    final gates = [Completer<void>(), Completer<void>()];
    var calls = 0;
    kit.adapter.on('GET', '/notifications', (_) async {
      final call = calls++;
      await gates[call].future;
      return FakeResponse.json(200, {
        'data': [
          {'id': 1, 'title': 'Version ${call + 1}', 'read_at': null},
        ],
        'meta': {'last_page': 1, 'unread_count': 1},
      });
    });
    useTallScreen(tester);
    await pumpApp(
      tester,
      BlocProvider<InboxBloc>(
        create: (_) => notifications.inboxBloc()..add(const InboxStarted()),
        child: const InboxPage(),
      ),
      mediaAuth: notifications.mediaAuth,
      scaffold: false,
    );
    await tester.pumpAndSettle();
    expect(find.byType(SkeletonListTile), findsWidgets);
    expect(find.text('Version 1'), findsNothing);

    gates[0].complete();
    await tester.pumpAndSettle();
    expect(find.byType(SkeletonListTile), findsNothing);
    expect(find.text('Version 1'), findsOneWidget);

    kit.pushUpdate(['notifications']);
    await letRealtimeArrive(tester);
    expect(calls, 2);
    expect(find.byType(SkeletonListTile), findsNothing);
    expect(find.text('Version 1'), findsOneWidget);

    gates[1].complete();
    await tester.pumpAndSettle();
    expect(find.text('Version 2'), findsOneWidget);
  });
}
