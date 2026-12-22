// UnsavedChangesGuard asks before Back throws input away, and only then.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/shared/style/app_theme.dart';
import 'package:luvzy_app/shared/widgets/busy_back_guard.dart';
import 'package:luvzy_app/shared/widgets/unsaved_changes_guard.dart';

void main() {
  final en = appText;
  var discarded = 0;

  setUp(() => discarded = 0);

  Future<void> pump(
    WidgetTester tester, {
    required bool dirty,
    bool busy = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => BusyBackGuard(
                    busy: busy,
                    child: UnsavedChangesGuard(
                      dirty: dirty,
                      onDiscard: () {
                        discarded++;
                        Navigator.of(context).pop();
                      },
                      child: const Scaffold(body: Text('form page')),
                    ),
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('not dirty: back leaves without asking', (tester) async {
    await pump(tester, dirty: false);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('form page'), findsNothing);
    expect(find.text(en.commonDiscardTitle), findsNothing);
    expect(discarded, 0);
  });

  testWidgets('dirty: back asks, Cancel keeps the page', (tester) async {
    await pump(tester, dirty: true);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(en.commonDiscardTitle), findsOneWidget);
    expect(find.text(en.commonDiscardMessage), findsOneWidget);
    await tester.tap(find.text(en.commonActionCancel));
    await tester.pumpAndSettle();
    expect(find.text('form page'), findsOneWidget);
    expect(discarded, 0);
  });

  testWidgets('dirty: Discard leaves through onDiscard', (tester) async {
    await pump(tester, dirty: true);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text(en.commonDiscardConfirm));
    await tester.pumpAndSettle();
    expect(discarded, 1);
    expect(find.text('form page'), findsNothing);
  });

  testWidgets('maybePop (an in-page Back) asks too', (tester) async {
    await pump(tester, dirty: true);
    final context = tester.element(find.text('form page'));
    // ignore: discarded_futures
    Navigator.maybePop(context);
    await tester.pumpAndSettle();
    expect(find.text(en.commonDiscardTitle), findsOneWidget);
  });

  testWidgets('busy shows only the busy toast, no dialog', (tester) async {
    await pump(tester, dirty: false, busy: true);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text(en.commonDiscardTitle), findsNothing);
    expect(find.text(en.commonBackBusy), findsOneWidget);
    expect(find.text('form page'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  });
}
