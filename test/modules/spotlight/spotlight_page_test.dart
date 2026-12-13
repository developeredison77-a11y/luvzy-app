// The Featured Spotlight page: what it is, quick plans, the month calendar,
// the summary and the bottom Activate bar; the girls' explanation.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/spotlight/data/models/spotlight_models.dart';
import 'package:luvzy_app/modules/spotlight/domain/entities/spotlight_availability.dart';
import 'package:luvzy_app/modules/spotlight/domain/entities/spotlight_booking.dart';
import 'package:luvzy_app/modules/spotlight/domain/entities/spotlight_quote.dart';
import 'package:luvzy_app/modules/spotlight/domain/entities/spotlight_settings.dart';
import 'package:luvzy_app/modules/spotlight/domain/repositories/spotlight_repository.dart';
import 'package:luvzy_app/modules/spotlight/domain/usecases/book_spotlight.dart';
import 'package:luvzy_app/modules/spotlight/domain/usecases/get_spotlight_availability.dart';
import 'package:luvzy_app/modules/spotlight/domain/usecases/get_spotlight_bookings.dart';
import 'package:luvzy_app/modules/spotlight/domain/usecases/get_spotlight_settings.dart';
import 'package:luvzy_app/modules/spotlight/domain/usecases/quote_spotlight.dart';
import 'package:luvzy_app/modules/spotlight/domain/usecases/watch_spotlight_changes.dart';
import 'package:luvzy_app/modules/spotlight/spotlight/presentation/bloc/spotlight_bloc.dart';
import 'package:luvzy_app/modules/spotlight/spotlight/presentation/bloc/spotlight_event.dart';
import 'package:luvzy_app/modules/spotlight/spotlight/presentation/bloc/spotlight_state.dart';
import 'package:luvzy_app/modules/spotlight/spotlight/presentation/pages/spotlight_page.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/payments_info.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/wallet_summary.dart';
import 'package:luvzy_app/modules/wallet/domain/repositories/wallet_repository.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_wallet_summary.dart';
import 'package:luvzy_app/shared/widgets/gradient_button.dart';

import '../../helpers/pump_app.dart';

final _en = appText;

class _Wallet implements WalletRepository {
  @override
  Future<WalletSummary> wallet() async =>
      const WalletSummary(balance: 500, payments: PaymentsInfo(enabled: false));
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('Unexpected wallet request');
}

/// Today is 2026-12-10. The 11th is taken, so the first 3 free days in a
/// row are the 12th to the 14th.
class _Spotlight implements SpotlightRepository {
  _Spotlight({this.canBook = true});

  final bool canBook;
  final quoted = <List<String>>[];

  /// The next quotes fail.
  Failure? quoteFailure;

  @override
  Stream<void> watchChanges() => const Stream.empty();

  @override
  Future<SpotlightSettings> settings() async => SpotlightSettings(
    enabled: true,
    visible: true,
    pricing: const SpotlightPricing(
      oneDay: 40,
      threeDay: 100,
      sevenDay: 200,
      customPerDay: 40,
    ),
    minimumDays: 1,
    maximumDays: 7,
    advanceDays: 20,
    timezone: 'UTC',
    cancellationPolicy: '',
    canBook: canBook,
  );

  @override
  Future<List<SpotlightDay>> availability({
    required String from,
    required String to,
  }) async => [
    const SpotlightDay(date: '2026-12-09', status: SpotlightDayStatus.past),
    const SpotlightDay(
      date: '2026-12-10',
      status: SpotlightDayStatus.available,
    ),
    const SpotlightDay(
      date: '2026-12-11',
      status: SpotlightDayStatus.reserved,
      bookedBy: SpotlightBooker(name: 'Rohan', isYou: false),
    ),
    for (var day = 12; day <= 24; day++)
      SpotlightDay(date: '2026-12-$day', status: SpotlightDayStatus.available),
    const SpotlightDay(
      date: '2026-12-25',
      status: SpotlightDayStatus.reserved,
      bookedBy: SpotlightBooker(name: 'Aman', isYou: true),
    ),
    const SpotlightDay(date: '2026-12-26', status: SpotlightDayStatus.reserved),
    for (var day = 27; day <= 30; day++)
      SpotlightDay(date: '2026-12-$day', status: SpotlightDayStatus.available),
    const SpotlightDay(
      date: '2026-12-31',
      status: SpotlightDayStatus.outsideWindow,
    ),
  ];

  @override
  Future<List<SpotlightBooking>> bookings() async => [];

  @override
  Future<SpotlightQuote> quote(List<String> dates) async {
    quoted.add(dates);
    final failure = quoteFailure;
    if (failure != null) throw failure;
    final three = dates.length == 3;
    return SpotlightQuote(
      dates: dates,
      dayCount: dates.length,
      packageCode: three
          ? 'three_day'
          : dates.length == 1
          ? 'one_day'
          : 'custom',
      coins: three ? 100 : 40 * dates.length,
      dailyRate: 40,
      discountCoins: three ? 20 : 0,
      balance: 500,
      missingCoins: 0,
      remainingBalance: 500 - (three ? 100 : 40 * dates.length),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('Unexpected Spotlight request');
}

SpotlightBloc _bloc(_Spotlight repo) => SpotlightBloc(
  getSettings: GetSpotlightSettings(repo),
  getAvailability: GetSpotlightAvailability(repo),
  quote: QuoteSpotlight(repo),
  book: BookSpotlight(repo),
  getBookings: GetSpotlightBookings(repo),
  getWalletSummary: GetWalletSummary(_Wallet()),
  watchChanges: WatchSpotlightChanges(repo),
  checkoutEnabled: false,
  quoteDelay: Duration.zero,
  now: () => DateTime.utc(2026, 12, 10),
)..add(const SpotlightStarted());

Future<void> _pump(
  WidgetTester tester,
  SpotlightBloc bloc, {
  double width = 390,
}) async {
  tester.view.physicalSize = Size(width * 3, 2400 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await pumpApp(
    tester,
    BlocProvider.value(value: bloc, child: const SpotlightPage()),
    scaffold: false,
  );
  await tester.pumpAndSettle();
}

GradientButton _activate(WidgetTester tester) => tester.widget<GradientButton>(
  find.widgetWithText(GradientButton, _en.spotlightActivate),
);

void main() {
  test('a quick plan picks the earliest free days in a row', () async {
    final repo = _Spotlight();
    final bloc = _bloc(repo);
    addTearDown(bloc.close);
    await bloc.stream.firstWhere((s) => s is SpotlightLoaded);
    final quoted = bloc.stream.firstWhere(
      (s) => s is SpotlightLoaded && s.draft.quote is QuoteReady,
    );
    bloc.add(const SpotlightPlanPicked(3));
    final state = await quoted as SpotlightLoaded;
    // The 11th is taken: the run starts on the 12th.
    expect(state.draft.dates, ['2026-12-12', '2026-12-13', '2026-12-14']);
    expect(state.catalog.firstRun(1), ['2026-12-10']);
    expect(state.catalog.firstRun(30), isNull);
  });

  testWidgets('boys: explains Spotlight, plans fill the bar and summary', (
    tester,
  ) async {
    final repo = _Spotlight();
    final bloc = _bloc(repo);
    addTearDown(bloc.close);
    await _pump(tester, bloc);

    expect(find.text(_en.spotlightIntroTitle), findsOneWidget);
    expect(find.text(_en.spotlightStepPickTitle), findsOneWidget);
    expect(find.text(_en.spotlightBarPick(1)), findsOneWidget);
    expect(_activate(tester).onPressed, isNull);

    await tester.tap(find.text('100 coins'));
    await tester.pumpAndSettle();
    expect(repo.quoted.last, ['2026-12-12', '2026-12-13', '2026-12-14']);
    expect(find.text(_en.spotlightBarTotal(3, '100')), findsOneWidget);
    expect(find.text(_en.spotlightSummaryTitle), findsOneWidget);
    expect(find.text(_en.spotlightLineDiscount), findsOneWidget);
    expect(_activate(tester).onPressed, isNotNull);

    await tester.tap(find.text(_en.spotlightClearAll));
    await tester.pumpAndSettle();
    expect(find.text(_en.spotlightSummaryTitle), findsNothing);
    expect(find.text(_en.spotlightBarPick(1)), findsOneWidget);
  });

  testWidgets(
    'boys: the calendar picks free days, taken days show who booked them',
    (tester) async {
      final repo = _Spotlight();
      final bloc = _bloc(repo);
      addTearDown(bloc.close);
      await _pump(tester, bloc);

      // Past and out-of-window days are not shown.
      expect(find.text('9'), findsNothing);
      expect(find.text('31'), findsNothing);
      expect(find.text(_en.spotlightLegendTaken), findsOneWidget);

      await tester.tap(find.text('11'));
      await tester.pumpAndSettle();
      expect(repo.quoted, isEmpty);
      expect(find.text(_en.spotlightBarPick(1)), findsOneWidget);
      await tester.tap(find.text(_en.commonActionClose));
      await tester.pumpAndSettle();

      await tester.tap(find.text('20'));
      await tester.pumpAndSettle();
      expect(repo.quoted.last, ['2026-12-20']);
      expect(find.text(_en.spotlightBarTotal(1, '40')), findsOneWidget);

      await tester.tap(find.text('20').first);
      await tester.pumpAndSettle();
      expect(find.text(_en.spotlightBarPick(1)), findsOneWidget);
    },
  );

  testWidgets('tapping a booked day shows who booked it, without quoting', (
    tester,
  ) async {
    final repo = _Spotlight();
    final bloc = _bloc(repo);
    addTearDown(bloc.close);
    await _pump(tester, bloc);

    final eleventh = tester.widget<Text>(find.text('11'));
    expect(eleventh.style?.decoration, TextDecoration.lineThrough);

    await tester.tap(find.text('11'));
    await tester.pumpAndSettle();
    expect(find.text(_en.spotlightBookedByName('Rohan')), findsOneWidget);
    expect(find.text('R'), findsOneWidget);
    expect(find.text('Dec 11, 2026'), findsOneWidget);
    expect(repo.quoted, isEmpty);

    await tester.tap(find.text(_en.commonActionClose));
    await tester.pumpAndSettle();
    expect(find.text(_en.spotlightBookedByName('Rohan')), findsNothing);
    expect(repo.quoted, isEmpty);
    expect(
      tester.widget<Text>(find.text('11')).style?.decoration,
      TextDecoration.lineThrough,
    );

    await tester.tap(find.text('25'));
    await tester.pumpAndSettle();
    expect(find.text(_en.spotlightBookedByYou), findsOneWidget);
    await tester.tap(find.text(_en.commonActionClose));
    await tester.pumpAndSettle();

    await tester.tap(find.text('26'));
    await tester.pumpAndSettle();
    expect(find.text(_en.spotlightBookedByUnknown), findsOneWidget);
    await tester.tap(find.text(_en.commonActionClose));
    await tester.pumpAndSettle();
    expect(repo.quoted, isEmpty);
  });

  testWidgets('girls: who picks the featured girl and how to be picked', (
    tester,
  ) async {
    final bloc = _bloc(_Spotlight(canBook: false));
    addTearDown(bloc.close);
    await _pump(tester, bloc);
    expect(find.text(_en.spotlightGirlTitle), findsOneWidget);
    expect(find.text(_en.spotlightGirlTipVerify), findsOneWidget);
    expect(find.text(_en.spotlightActivate), findsNothing);
    expect(find.text(_en.spotlightBackHome), findsOneWidget);
  });

  testWidgets('a failed price shows why in the bottom bar', (tester) async {
    const failure = Failure(FailureKind.unknown);
    final repo = _Spotlight()..quoteFailure = failure;
    final bloc = _bloc(repo);
    addTearDown(bloc.close);
    await _pump(tester, bloc);
    await tester.tap(find.text('20'));
    await tester.pumpAndSettle();
    expect(find.text(_en.failureMessage(failure)), findsWidgets);
    expect(_activate(tester).onPressed, isNull);
  });

  testWidgets('the bottom bar fits a 320 dp phone at double text size', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final bloc = _bloc(_Spotlight());
    addTearDown(bloc.close);
    await _pump(tester, bloc, width: 320);
    expect(tester.takeException(), isNull);
    bloc.add(const SpotlightPlanPicked(3));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text(_en.spotlightBarTotal(3, '100')), findsOneWidget);
    expect(_activate(tester).onPressed, isNotNull);
  });

  testWidgets('screen readers can tap plans and days', (tester) async {
    final semantics = tester.ensureSemantics();
    final repo = _Spotlight();
    final bloc = _bloc(repo);
    addTearDown(bloc.close);
    await _pump(tester, bloc);
    final plan = find.bySemanticsLabel(RegExp(r'^3 days, 100 coins'));
    expect(
      tester.getSemantics(plan),
      matchesSemantics(
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        hasSelectedState: true,
        hasTapAction: true,
        label: tester.getSemantics(plan).label,
      ),
    );
    final day = find.semantics.byLabel(RegExp(r'Dec 20'));
    tester.semantics.tap(day);
    await tester.pumpAndSettle();
    expect(repo.quoted.last, ['2026-12-20']);
    semantics.dispose();
  });

  testWidgets('screen readers can open who booked a reserved day', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final repo = _Spotlight();
    final bloc = _bloc(repo);
    addTearDown(bloc.close);
    await _pump(tester, bloc);
    final day = find.semantics.byLabel(RegExp(r'Dec 11.*Booked'));
    expect(
      day.evaluate().single,
      matchesSemantics(
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        hasSelectedState: true,
        hasTapAction: true,
        label: day.evaluate().single.label,
        hint: _en.spotlightDayBookedHint,
      ),
    );
    tester.semantics.tap(day);
    await tester.pumpAndSettle();
    expect(find.text(_en.spotlightBookedByName('Rohan')), findsOneWidget);
    expect(repo.quoted, isEmpty);
    semantics.dispose();
  });

  test('day model parses booked_by and ignores malformed values', () {
    SpotlightDay parse(Object? bookedBy) => SpotlightDayModel.fromJson({
      'date': '2026-12-13',
      'status': 'reserved',
      'booked_by': bookedBy,
    });
    expect(
      parse({'name': 'Rohan Mehta', 'is_you': false}).bookedBy,
      const SpotlightBooker(name: 'Rohan Mehta', isYou: false),
    );
    expect(
      parse({'name': 'Aman', 'is_you': true}).bookedBy,
      const SpotlightBooker(name: 'Aman', isYou: true),
    );
    expect(parse(null).bookedBy, isNull);
    expect(parse('Rohan').bookedBy, isNull);
    expect(parse({'name': '  ', 'is_you': true}).bookedBy, isNull);
    expect(parse({'is_you': true}).bookedBy, isNull);
  });
}
