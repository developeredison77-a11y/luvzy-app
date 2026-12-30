import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/earnings/domain/entities/earnings_transaction.dart';
import 'package:luvzy_app/modules/earnings/earnings/presentation/widgets/activity_tiles.dart';

import '../../helpers/pump_app.dart';

void main() {
  Future<void> pump(WidgetTester tester, EarningsTransaction item) =>
      pumpApp(tester, EarningsTransactionTile(item: item));

  testWidgets('a per-call row shows duration, earned and the net amount', (
    tester,
  ) async {
    await pump(
      tester,
      EarningsTransaction(
        id: 'call:7',
        type: 'video',
        amountPaise: 720,
        date: DateTime(2026, 11, 10, 10),
        minutes: 3,
        earnedPaise: 720,
        reducedPaise: 0,
        durationSeconds: 125,
      ),
    );

    expect(find.text('Video call'), findsOneWidget);
    expect(find.text('2:05 · Earned ₹7.20'), findsOneWidget);
    expect(find.text('+₹7.20'), findsOneWidget);
    expect(find.textContaining('Reduced'), findsNothing);
  });

  testWidgets('a short-call reduction shows only when above zero', (
    tester,
  ) async {
    await pump(
      tester,
      const EarningsTransaction(
        id: 'call:8',
        type: 'audio',
        amountPaise: 120,
        minutes: 2,
        earnedPaise: 240,
        reducedPaise: 120,
      ),
    );

    expect(find.text('2 min · Earned ₹2.40'), findsOneWidget);
    expect(find.text('Reduced −₹1.20'), findsOneWidget);
    expect(find.text('+₹1.20'), findsOneWidget);
  });

  testWidgets('a row without call details shows no details line', (
    tester,
  ) async {
    await pump(
      tester,
      const EarningsTransaction(id: '9', type: 'gift', amountPaise: 1800),
    );

    expect(find.textContaining('Earned'), findsNothing);
    expect(find.textContaining(' min'), findsNothing);
  });

  testWidgets('a fully reduced call shows a zero net with the reduction', (
    tester,
  ) async {
    await pump(
      tester,
      const EarningsTransaction(
        id: 'call:10',
        type: 'video',
        amountPaise: 0,
        minutes: 1,
        earnedPaise: 240,
        reducedPaise: 240,
        durationSeconds: 5,
      ),
    );

    expect(find.text('0:05 · Earned ₹2.40'), findsOneWidget);
    expect(find.text('Reduced −₹2.40'), findsOneWidget);
    expect(find.text('+₹0.00'), findsOneWidget);
  });

  testWidgets('a legacy per-minute row renders without call details', (
    tester,
  ) async {
    await pump(
      tester,
      EarningsTransaction(
        id: '11',
        type: 'video',
        amountPaise: 240,
        date: DateTime(2026, 11, 10, 10),
        reference: 'call:5:minute:1',
      ),
    );

    expect(find.text('Video call'), findsOneWidget);
    expect(find.text('+₹2.40'), findsOneWidget);
    expect(find.textContaining('Earned'), findsNothing);
    expect(find.textContaining('Reduced'), findsNothing);
    expect(find.textContaining(' min'), findsNothing);
  });

  testWidgets('a per-call row does not overflow at text scale 2.0', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpApp(
      tester,
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        // Rows live in a scrolling list, so the height is unbounded.
        child: SingleChildScrollView(
          child: EarningsTransactionTile(
            item: EarningsTransaction(
              id: 'call:12',
              type: 'video',
              amountPaise: 480,
              date: DateTime(2026, 11, 10, 10),
              minutes: 3,
              earnedPaise: 720,
              reducedPaise: 240,
              durationSeconds: 125,
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Reduced −₹2.40'), findsOneWidget);
  });
}
