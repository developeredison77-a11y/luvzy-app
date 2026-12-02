import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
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
import 'package:luvzy_app/modules/wallet/domain/entities/payments_info.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/wallet_summary.dart';
import 'package:luvzy_app/modules/wallet/domain/repositories/wallet_repository.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_wallet_summary.dart';

class _Wallet implements WalletRepository {
  @override
  Future<WalletSummary> wallet() async =>
      const WalletSummary(balance: 50, payments: PaymentsInfo(enabled: false));
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('Unexpected wallet request');
}

class _Spotlight implements SpotlightRepository {
  final updates = StreamController<void>.broadcast();
  final booked = <String>[];
  final first = Completer<SpotlightBookingResult>();
  int missing = 0;
  @override
  Stream<void> watchChanges() => updates.stream;
  @override
  Future<SpotlightSettings> settings() async => const SpotlightSettings(
    enabled: true,
    visible: true,
    pricing: SpotlightPricing(
      oneDay: 40,
      threeDay: 100,
      sevenDay: 200,
      customPerDay: 40,
    ),
    minimumDays: 1,
    maximumDays: 7,
    advanceDays: 30,
    timezone: 'UTC',
    cancellationPolicy: '',
    canBook: true,
  );
  @override
  Future<List<SpotlightDay>> availability({
    required String from,
    required String to,
  }) async => const [
    SpotlightDay(date: '2026-12-10', status: SpotlightDayStatus.available),
  ];
  @override
  Future<List<SpotlightBooking>> bookings() async => [];
  @override
  Future<SpotlightQuote> quote(List<String> dates) async => SpotlightQuote(
    dates: dates,
    dayCount: dates.length,
    packageCode: 'one_day',
    coins: 40,
    dailyRate: 40,
    discountCoins: 0,
    balance: 50,
    missingCoins: missing,
    remainingBalance: 10,
  );
  @override
  Future<SpotlightBookingResult> book({
    required List<String> dates,
    required String idempotencyKey,
  }) {
    booked.add(idempotencyKey);
    if (booked.length == 1) return first.future;
    return Future.value(
      const SpotlightBookingResult(
        booking: SpotlightBooking(
          reference: 'SPL-test',
          dates: ['2026-12-10'],
          dayCount: 1,
          packageCode: 'one_day',
          coinsCharged: 40,
          status: SpotlightBookingStatus.confirmed,
          paymentStatus: SpotlightPaymentStatus.paid,
        ),
        walletBalance: 10,
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('Unexpected Spotlight request');
}

void main() {
  test(
    'booking blocks insufficient quote, suppresses duplicates and retries lost response with same key',
    () async {
      final repo = _Spotlight();
      final bloc = SpotlightBloc(
        getSettings: GetSpotlightSettings(repo),
        getAvailability: GetSpotlightAvailability(repo),
        quote: QuoteSpotlight(repo),
        book: BookSpotlight(repo),
        getBookings: GetSpotlightBookings(repo),
        getWalletSummary: GetWalletSummary(_Wallet()),
        watchChanges: WatchSpotlightChanges(repo),
        checkoutEnabled: false,
        quoteDelay: Duration.zero,
        now: () => DateTime.utc(2026, 12, 2),
        newKey: () => 'booking-key',
      );
      addTearDown(() async {
        await bloc.close();
        await repo.updates.close();
      });
      final loaded = bloc.stream.firstWhere((s) => s is SpotlightLoaded);
      bloc.add(const SpotlightStarted());
      expect((await loaded as SpotlightLoaded).catalog.coinTopUp, isFalse);
      repo.missing = 5;
      final insufficient = bloc.stream.firstWhere(
        (s) => s is SpotlightLoaded && s.draft.quote is QuoteReady,
      );
      bloc.add(const SpotlightDateToggled('2026-12-10'));
      await insufficient;
      bloc.add(const SpotlightBookRequested());
      await Future<void>.delayed(Duration.zero);
      expect(repo.booked, isEmpty);
      final clear = bloc.stream.firstWhere(
        (s) => s is SpotlightLoaded && s.draft.dates.isEmpty,
      );
      bloc.add(const SpotlightDatesCleared());
      await clear;
      repo.missing = 0;
      final affordable = bloc.stream.firstWhere(
        (s) => s is SpotlightLoaded && s.draft.quote is QuoteReady,
      );
      bloc.add(const SpotlightDateToggled('2026-12-10'));
      await affordable;
      final sending = bloc.stream.firstWhere(
        (s) => s is SpotlightLoaded && s.submission.sending,
      );
      bloc.add(const SpotlightBookRequested());
      await sending;
      bloc.add(const SpotlightBookRequested());
      await Future<void>.delayed(Duration.zero);
      expect(repo.booked, ['booking-key']);
      final failed = bloc.stream.firstWhere(
        (s) => s is SpotlightLoaded && s.submission.failure != null,
      );
      repo.first.completeError(const Failure(FailureKind.network));
      await failed;
      final success = bloc.stream.firstWhere(
        (s) => s is SpotlightLoaded && s.submission.booked != null,
      );
      bloc.add(const SpotlightBookRequested());
      final done = await success as SpotlightLoaded;
      expect(repo.booked, ['booking-key', 'booking-key']);
      expect(done.catalog.balance, 10);
    },
  );
}
