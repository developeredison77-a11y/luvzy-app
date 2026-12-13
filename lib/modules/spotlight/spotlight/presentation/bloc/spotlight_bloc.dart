import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/utils/uuid.dart';
import '../../../../wallet/domain/entities/wallet_summary.dart';
import '../../../../wallet/domain/usecases/get_wallet_summary.dart';
import '../../../domain/entities/spotlight_availability.dart';
import '../../../domain/entities/spotlight_booking.dart';
import '../../../domain/entities/spotlight_settings.dart';
import '../../../domain/usecases/book_spotlight.dart';
import '../../../domain/usecases/get_spotlight_availability.dart';
import '../../../domain/usecases/get_spotlight_bookings.dart';
import '../../../domain/usecases/get_spotlight_settings.dart';
import '../../../domain/usecases/quote_spotlight.dart';
import '../../../domain/usecases/watch_spotlight_changes.dart';
import 'spotlight_event.dart';
import 'spotlight_state.dart';

/// Featured Spotlight: the server's rules and calendar, the chosen dates,
/// the server's quote and the booking. Coins are spent by the server; this
/// bloc shows its quote exactly, never recomputes a price, and never sends
/// a booking twice (one in flight at a time, one idempotency key per set
/// of dates).
class SpotlightBloc extends Bloc<SpotlightEvent, SpotlightState> {
  SpotlightBloc({
    required GetSpotlightSettings getSettings,
    required GetSpotlightAvailability getAvailability,
    required QuoteSpotlight quote,
    required BookSpotlight book,
    required GetSpotlightBookings getBookings,
    required GetWalletSummary getWalletSummary,
    required WatchSpotlightChanges watchChanges,
    required bool checkoutEnabled,
    this.quoteDelay = const Duration(milliseconds: 180),
    DateTime Function() now = DateTime.now,
    String Function() newKey = uuidV4,
  }) : _getSettings = getSettings,
       _getAvailability = getAvailability,
       _quote = quote,
       _book = book,
       _getBookings = getBookings,
       _getWalletSummary = getWalletSummary,
       _watchChanges = watchChanges,
       _checkoutEnabled = checkoutEnabled,
       _now = now,
       _newKey = newKey,
       super(const SpotlightInitial()) {
    on<SpotlightStarted>(_onStarted);
    on<SpotlightRetried>((event, emit) => _load(emit, showLoading: true));
    on<SpotlightRefreshRequested>(_onRefresh);
    on<SpotlightDateToggled>(_onToggled);
    on<SpotlightDateRemoved>(_onRemoved);
    on<SpotlightDatesCleared>(_onCleared);
    on<SpotlightPlanPicked>(_onPlanPicked);
    on<SpotlightBookRequested>(_onBook);
  }

  /// The wait after the last tap before the quote is asked (the server
  /// limits quotes to 30 a minute).
  final Duration quoteDelay;

  final GetSpotlightSettings _getSettings;
  final GetSpotlightAvailability _getAvailability;
  final QuoteSpotlight _quote;
  final BookSpotlight _book;
  final GetSpotlightBookings _getBookings;
  final GetWalletSummary _getWalletSummary;
  final WatchSpotlightChanges _watchChanges;
  final bool _checkoutEnabled;
  final DateTime Function() _now;
  final String Function() _newKey;

  StreamSubscription<void>? _changes;
  int _generation = 0;
  int _quoteGeneration = 0;
  bool _booking = false;

  /// One key per set of dates until the booking succeeds: a retry of the
  /// same dates (a lost answer, a refusal) never charges twice.
  String? _bookingKey;
  String? _bookingDates;

  Future<void> _onStarted(
    SpotlightStarted event,
    Emitter<SpotlightState> emit,
  ) async {
    await _changes?.cancel();
    _changes = _watchChanges().listen(
      (_) => add(const SpotlightRefreshRequested()),
    );
    await _load(emit, showLoading: true);
  }

  Future<void> _onRefresh(
    SpotlightRefreshRequested event,
    Emitter<SpotlightState> emit,
  ) async {
    try {
      final current = state;
      // Never replace a booking in flight with a reload.
      if (current is SpotlightLoaded && current.submission.sending) return;
      await _load(emit, showLoading: current is! SpotlightLoaded);
    } finally {
      event.done?.complete();
    }
  }

  /// From yesterday (UTC) far enough ahead to cover the booking window in
  /// any timezone; the server marks past and out-of-window days, so "today"
  /// is read from its answer.
  ({String from, String to}) _window(SpotlightSettings settings) {
    final now = _now().toUtc();
    final start = DateTime.utc(
      now.year,
      now.month,
      now.day,
    ).subtract(const Duration(days: 1));
    final span = (settings.advanceDays + 3).clamp(1, 365);
    return (
      from: _isoDate(start),
      to: _isoDate(start.add(Duration(days: span))),
    );
  }

  static String _isoDate(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  Future<WalletSummary?> _walletOrNull() async {
    try {
      return await _getWalletSummary();
    } on Failure {
      return null;
    }
  }

  Future<void> _load(
    Emitter<SpotlightState> emit, {
    required bool showLoading,
  }) async {
    final generation = ++_generation;
    if (showLoading) emit(const SpotlightLoading());
    try {
      final settings = await _getSettings();
      var days = const <SpotlightDay>[];
      List<SpotlightBooking> bookings;
      WalletSummary? wallet;
      if (settings.canBook) {
        final window = _window(settings);
        final results = await Future.wait<Object?>([
          _getAvailability(from: window.from, to: window.to),
          _getBookings(),
          _walletOrNull(),
        ]);
        days = results[0]! as List<SpotlightDay>;
        bookings = results[1]! as List<SpotlightBooking>;
        wallet = results[2] as WalletSummary?;
      } else {
        // The team picks the featured girls: no calendar, quote or wallet.
        bookings = await _getBookings();
      }
      if (generation != _generation || isClosed) return;
      final catalog = SpotlightCatalog(
        settings: settings,
        days: days,
        bookings: bookings,
        balance: wallet?.balance,
        coinTopUp: _checkoutEnabled && (wallet?.payments.enabled ?? false),
      );
      final previous = state;
      // The chosen dates that can still be booked stay chosen.
      final kept = previous is SpotlightLoaded
          ? [
              for (final date in previous.draft.dates)
                if (catalog.dayOf(date)?.bookable ?? false) date,
            ]
          : const <String>[];
      emit(
        SpotlightLoaded(
          catalog: catalog,
          draft: SpotlightDraft(dates: kept),
          submission: previous is SpotlightLoaded
              ? previous.submission
              : const SpotlightSubmission.idle(),
        ),
      );
      if (kept.isNotEmpty) await _requote(emit, delay: Duration.zero);
    } on Failure catch (failure) {
      if (generation != _generation || isClosed) return;
      // A failed background refresh keeps what is on screen.
      if (state is! SpotlightLoaded) emit(SpotlightFailure(failure));
    }
  }

  Future<void> _onToggled(
    SpotlightDateToggled event,
    Emitter<SpotlightState> emit,
  ) async {
    final current = state;
    if (current is! SpotlightLoaded || current.submission.sending) return;
    final settings = current.catalog.settings;
    if (!settings.canBook) return;
    final chosen = current.draft.dates;
    List<String> next;
    if (chosen.contains(event.date)) {
      next = [
        for (final date in chosen)
          if (date != event.date) date,
      ];
    } else {
      if (!(current.catalog.dayOf(event.date)?.bookable ?? false)) return;
      if (chosen.length + 1 > settings.maximumDays) {
        emit(
          SpotlightLoaded(
            catalog: current.catalog,
            draft: SpotlightDraft(
              dates: chosen,
              quote: current.draft.quote,
              limitReached: true,
            ),
            submission: const SpotlightSubmission.idle(),
          ),
        );
        return;
      }
      next = [...chosen, event.date]..sort();
    }
    await _choose(emit, current.catalog, next);
  }

  Future<void> _onRemoved(
    SpotlightDateRemoved event,
    Emitter<SpotlightState> emit,
  ) async {
    final current = state;
    if (current is! SpotlightLoaded || current.submission.sending) return;
    await _choose(emit, current.catalog, [
      for (final date in current.draft.dates)
        if (date != event.date) date,
    ]);
  }

  Future<void> _onCleared(
    SpotlightDatesCleared event,
    Emitter<SpotlightState> emit,
  ) async {
    final current = state;
    if (current is! SpotlightLoaded || current.submission.sending) return;
    await _choose(emit, current.catalog, const []);
  }

  Future<void> _onPlanPicked(
    SpotlightPlanPicked event,
    Emitter<SpotlightState> emit,
  ) async {
    final current = state;
    if (current is! SpotlightLoaded || current.submission.sending) return;
    final settings = current.catalog.settings;
    if (!settings.canBook ||
        event.days < settings.minimumDays ||
        event.days > settings.maximumDays) {
      return;
    }
    final run = current.catalog.firstRun(event.days);
    if (run == null) return;
    await _choose(emit, current.catalog, run);
  }

  /// Sets the chosen dates and asks the server for their price.
  Future<void> _choose(
    Emitter<SpotlightState> emit,
    SpotlightCatalog catalog,
    List<String> dates,
  ) async {
    emit(
      SpotlightLoaded(
        catalog: catalog,
        draft: SpotlightDraft(
          dates: dates,
          quote: dates.isEmpty ? const QuoteNone() : const QuoteLoading(),
        ),
      ),
    );
    await _requote(emit, delay: quoteDelay);
  }

  Future<void> _requote(
    Emitter<SpotlightState> emit, {
    required Duration delay,
  }) async {
    final generation = ++_quoteGeneration;
    final start = state;
    if (start is! SpotlightLoaded || start.draft.dates.isEmpty) return;
    final dates = start.draft.dates;
    emit(
      SpotlightLoaded(
        catalog: start.catalog,
        draft: SpotlightDraft(dates: dates, quote: const QuoteLoading()),
        submission: start.submission,
      ),
    );
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (generation != _quoteGeneration || isClosed) return;
    QuoteStatus result;
    try {
      result = QuoteReady(await _quote(dates));
    } on Failure catch (failure) {
      result = QuoteFailed(failure);
    }
    if (generation != _quoteGeneration || isClosed) return;
    final latest = state;
    if (latest is! SpotlightLoaded || !listEquals(latest.draft.dates, dates)) {
      return;
    }
    emit(
      SpotlightLoaded(
        catalog: latest.catalog,
        draft: SpotlightDraft(dates: dates, quote: result),
        submission: latest.submission,
      ),
    );
  }

  Future<void> _onBook(
    SpotlightBookRequested event,
    Emitter<SpotlightState> emit,
  ) async {
    if (_booking) return;
    final current = state;
    if (current is! SpotlightLoaded) return;
    final settings = current.catalog.settings;
    final status = current.draft.quote;
    final dates = current.draft.dates;
    if (status is! QuoteReady ||
        !status.quote.affordable ||
        !settings.canBook ||
        !settings.enabled ||
        !settings.visible ||
        dates.length < settings.minimumDays) {
      return;
    }
    _booking = true;
    try {
      emit(
        SpotlightLoaded(
          catalog: current.catalog,
          draft: current.draft,
          submission: const SpotlightSubmission(sending: true),
        ),
      );
      final signature = dates.join(',');
      if (_bookingDates != signature) {
        _bookingDates = signature;
        _bookingKey = _newKey();
      }
      try {
        final result = await _book(
          dates: dates,
          idempotencyKey: _bookingKey ?? _newKey(),
        );
        _bookingKey = null;
        _bookingDates = null;
        _quoteGeneration++;
        emit(
          SpotlightLoaded(
            catalog: SpotlightCatalog(
              settings: settings,
              days: current.catalog.days,
              bookings: [result.booking, ...current.catalog.bookings],
              balance: result.walletBalance,
              coinTopUp: current.catalog.coinTopUp,
            ),
            submission: SpotlightSubmission(booked: result),
          ),
        );
        await _reloadDays(emit, settings);
      } on Failure catch (failure) {
        if (isClosed) return;
        emit(
          SpotlightLoaded(
            catalog: current.catalog,
            draft: current.draft,
            submission: SpotlightSubmission(failure: failure),
          ),
        );
      }
    } finally {
      _booking = false;
    }
  }

  /// The calendar after a booking (the booked days are taken now).
  Future<void> _reloadDays(
    Emitter<SpotlightState> emit,
    SpotlightSettings settings,
  ) async {
    try {
      final window = _window(settings);
      final days = await _getAvailability(from: window.from, to: window.to);
      final latest = state;
      if (latest is! SpotlightLoaded || isClosed) return;
      emit(
        SpotlightLoaded(
          catalog: SpotlightCatalog(
            settings: latest.catalog.settings,
            days: days,
            bookings: latest.catalog.bookings,
            balance: latest.catalog.balance,
            coinTopUp: latest.catalog.coinTopUp,
          ),
          draft: latest.draft,
          submission: latest.submission,
        ),
      );
    } on Failure {
      // The next refresh corrects the calendar.
    }
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    return super.close();
  }
}
